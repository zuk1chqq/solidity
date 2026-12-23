const { test, before, after } = require("node:test");
const assert = require("node:assert");
const fs = require("node:fs");
const path = require("node:path");
const solc = require("solc");
const ganache = require("ganache");
const { BrowserProvider, ContractFactory, parseEther } = require("ethers");

let provider, chain, owner, alice, bob, carol, compiled;

function compile() {
  const folder = path.join(__dirname, "..", "contracts");
  const sources = {};
  for (const file of fs.readdirSync(folder)) {
    sources[file] = { content: fs.readFileSync(path.join(folder, file), "utf8") };
  }
  const output = JSON.parse(solc.compile(JSON.stringify({
    language: "Solidity",
    sources,
    settings: { evmVersion: "paris", outputSelection: { "*": { "*": ["abi", "evm.bytecode.object"] } } },
  })));
  const errors = (output.errors ?? []).map((e) => e.formattedMessage);
  if (errors.length > 0) throw new Error(errors.join("\n"));
  return Object.assign({}, ...Object.values(output.contracts));
}

async function deploy(name, ...args) {
  const { abi, evm } = compiled[name];
  const contract = await new ContractFactory(abi, evm.bytecode.object, owner).deploy(...args);
  await contract.waitForDeployment();
  return contract;
}

const run = async (transaction) => (await transaction).wait();
// staticCall виконує функцію без запису в блокчейн, і тоді видно причину відмови з require
const mustFail = (method, args, text) =>
  assert.rejects(method.staticCall(...args), (error) => (error.reason ?? error.message).includes(text));

async function skipTime(seconds) {
  await chain.request({ method: "evm_increaseTime", params: [seconds] });
  await chain.request({ method: "evm_mine", params: [] });
}

before(async () => {
  compiled = compile();
  chain = ganache.provider({ logging: { quiet: true } });
  provider = new BrowserProvider(chain, undefined, { cacheTimeout: -1 });
  [owner, alice, bob, carol] = await Promise.all([0, 1, 2, 3].map((i) => provider.getSigner(i)));
});

after(() => chain.disconnect());

test("Counter", async () => {
  const counter = await deploy("Counter");
  await mustFail(counter.decrement, [], "дорівнює нулю");
  await run(counter.increment());
  await run(counter.increment());
  await run(counter.decrement());
  assert.equal(await counter.getCount(), 1n);
});

test("TaskList", async () => {
  const list = await deploy("TaskList");
  for (const text of ["перша", "друга", "третя"]) await run(list.addTask(text));
  await run(list.removeTask(0));
  assert.deepEqual([...(await list.getTasks())], ["друга", "третя"]);
  assert.equal((await list.connect(alice).getTasks()).length, 0);
  await mustFail(list.removeTask, [5], "Такої задачі немає");
});

test("Store", async () => {
  const store = await deploy("Store");
  await run(store.addProduct("Книга", parseEther("1")));
  await run(store.addProduct("Чашка", parseEther("2")));
  await mustFail(store.connect(alice).buyProduct, [0, { value: parseEther("0.5") }], "дорівнює ціні");

  const balance = await provider.getBalance(owner.address);
  await run(store.connect(alice).buyProduct(0, { value: parseEther("1") }));
  assert.equal((await provider.getBalance(owner.address)) - balance, parseEther("1"));

  await mustFail(store.connect(bob).buyProduct, [0, { value: parseEther("1") }], "уже продано");
  const available = await store.getAvailableProducts();
  assert.deepEqual(available.map((p) => p.name), ["Чашка"]);
});

test("Voting", async () => {
  const voting = await deploy("Voting", ["Олена", "Іван"]);
  await run(voting.vote(1));
  await run(voting.connect(alice).vote(1));
  await run(voting.connect(bob).vote(0));
  await mustFail(voting.vote, [0], "вже голосували");
  await mustFail(voting.connect(carol).vote, [9], "кандидата немає");
  assert.deepEqual((await voting.getResults()).map((c) => c.votes), [1n, 2n]);
});

test("Subscription", async () => {
  const subscription = await deploy("Subscription", 1000, 30);
  await mustFail(subscription.connect(alice).subscribe, [{ value: 1 }], "вартості підписки");
  await run(subscription.connect(alice).subscribe({ value: 1000 }));
  await run(subscription.connect(alice).subscribe({ value: 1000 }));
  await skipTime(45 * 24 * 3600);
  assert.equal(await subscription.isActive(alice.address), true);
  await skipTime(16 * 24 * 3600);
  assert.equal(await subscription.isActive(alice.address), false);

  await mustFail(subscription.connect(alice).setPrice, [5], "лише адміністратору");
  await run(subscription.setPrice(5));
  assert.equal(await subscription.price(), 5n);
  await run(subscription.withdraw());
  assert.equal(await provider.getBalance(await subscription.getAddress()), 0n);
});

test("CommunityFund", async () => {
  const fund = await deploy("CommunityFund", 10);
  await run(fund.connect(alice).proposeProject("Парк", 1000));
  await run(fund.connect(bob).proposeProject("Бібліотека", 100));
  await run(fund.connect(carol).donate({ value: 600 }));
  await run(fund.donate({ value: 300 }));

  await run(fund.vote(0));
  await run(fund.connect(alice).vote(0));
  await run(fund.connect(bob).vote(1));
  await mustFail(fund.vote, [1], "вже голосували");
  await mustFail(fund.finalize, [], "ще триває");

  await skipTime(601);
  await mustFail(fund.connect(carol).vote, [1], "Голосування завершено");
  await run(fund.finalize());

  // 900 wei: 2/3 голосів дають 600; для другого 300, але він просив лише 100
  assert.deepEqual((await fund.getProjects()).map((p) => p.allocated), [600n, 100n]);
  assert.equal(await fund.leftover(), 200n);

  await mustFail(fund.connect(bob).withdraw, [0], "не ваш проєкт");
  await run(fund.connect(alice).withdraw(0));
  await mustFail(fund.connect(alice).withdraw, [0], "Немає коштів");
  await run(fund.connect(bob).withdraw(1));
  await run(fund.connect(carol).refund());
  await run(fund.refund());
  await mustFail(fund.refund, [], "Немає коштів");
  assert.ok((await provider.getBalance(await fund.getAddress())) <= 1n); // лишається тільки округлення
});
