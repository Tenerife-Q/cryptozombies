import { expect } from "chai";
import { network } from "hardhat";
import type { MockKitty } from "../types/ethers-contracts/MockKitty.js";
import type { ZombieFeeding } from "../types/ethers-contracts/ZombieFeeding.sol/ZombieFeeding.js";

const { ethers } = await network.create();

describe("ZombieFeeding", function () {
  let zombieFeeding: ZombieFeeding;
  let mockKitty: MockKitty;
  let alice: Awaited<ReturnType<typeof ethers.getSigners>>[number];
  let bob: Awaited<ReturnType<typeof ethers.getSigners>>[number];

  const KITTY_GENES = 9876543210123456n;

  beforeEach(async function () {
    [alice, bob] = await ethers.getSigners();
    zombieFeeding = (await ethers.deployContract("ZombieFeeding")) as ZombieFeeding;
    mockKitty = (await ethers.deployContract("MockKitty")) as MockKitty;
  });

  async function createAliceZombie(name = "AlphaZombie") {
    await zombieFeeding.connect(alice).createRandomZombie(name);
    const [, dna] = await zombieFeeding.zombies(0);
    return dna;
  }

  it("can call the inherited createRandomZombie function", async function () {
    await zombieFeeding.connect(alice).createRandomZombie("AlphaZombie");

    expect(await zombieFeeding.ownerZombieCount(alice.address)).to.equal(1n);
    expect(await zombieFeeding.zombieToOwner(0)).to.equal(alice.address);
  });

  it("rejects a non-owner feeding someone else's zombie", async function () {
    await createAliceZombie();

    await expect(
      zombieFeeding.connect(bob).feedAndMultiply(0, 123456n, "zombie")
    ).to.be.revertedWith("ZombieFeeding: Only owner can feed this zombie");
  });

  it("creates a second zombie with the average of both DNA values", async function () {
    const originalDna = await createAliceZombie();
    const targetDna = 1234567890123456n;
    const expectedDna = (originalDna + targetDna) / 2n;

    await zombieFeeding
      .connect(alice)
      .feedAndMultiply(0, targetDna, "zombie");

    const [name, newDna] = await zombieFeeding.zombies(1);
    expect(name).to.equal("NoName");
    expect(newDna).to.equal(expectedDna);
    expect(await zombieFeeding.ownerZombieCount(alice.address)).to.equal(2n);
  });

  it("replaces the last two DNA digits with 99 when feeding on a kitty", async function () {
    const originalDna = await createAliceZombie();
    const expectedAverage = (originalDna + KITTY_GENES) / 2n;
    const expectedDna = expectedAverage - (expectedAverage % 100n) + 99n;

    await zombieFeeding.connect(alice).setKittyContractAddress(mockKitty);
    await zombieFeeding.connect(alice).feedOnKitty(0, 7);

    const [, newDna] = await zombieFeeding.zombies(1);
    expect(newDna).to.equal(expectedDna);
    expect(newDna % 100n).to.equal(99n);
  });
});
