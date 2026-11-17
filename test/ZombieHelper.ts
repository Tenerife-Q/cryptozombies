import { expect } from "chai";
import { network } from "hardhat";
import type { ZombieHelper } from "../types/ethers-contracts/ZombieHelper.js";

const { ethers, networkHelpers } = await network.create();

describe("ZombieHelper", function () {
  let zombieHelper: ZombieHelper;
  let alice: Awaited<ReturnType<typeof ethers.getSigners>>[number];
  let bob: Awaited<ReturnType<typeof ethers.getSigners>>[number];

  beforeEach(async function () {
    [alice, bob] = await ethers.getSigners();
    zombieHelper = (await ethers.deployContract("ZombieHelper")) as ZombieHelper;
  });

  async function createZombie(name: string, signer = alice) {
    await zombieHelper.connect(signer).createRandomZombie(name);
  }

  async function setZombieLevel(level: bigint) {
    const zombiesDataSlot = ethers.keccak256(ethers.zeroPadValue("0x00", 32));
    const levelSlot = ethers.toBeHex(BigInt(zombiesDataSlot) + 2n, 32);
    await networkHelpers.setStorageAt(
      await zombieHelper.getAddress(),
      levelSlot,
      ethers.zeroPadValue(ethers.toBeHex(level), 32),
    );
  }

  it("rejects changing the name when the zombie is below level 2", async function () {
    await createZombie("AlphaZombie");

    const [, , level] = await zombieHelper.zombies(0);
    expect(level).to.equal(1n);

    await expect(
      zombieHelper.connect(alice).changeName(0, "RenamedZombie"),
    ).to.be.revertedWith("ZombieHelper: Zombie level is too low");
  });

  it("allows the owner to change the name at level 2", async function () {
    await createZombie("AlphaZombie");
    await setZombieLevel(2n);

    await zombieHelper.connect(alice).changeName(0, "RenamedZombie");

    const [name] = await zombieHelper.zombies(0);
    expect(name).to.equal("RenamedZombie");
  });

  it("requires level 20 before allowing custom DNA", async function () {
    await createZombie("AlphaZombie");
    const newDna = 1234567890123456n;

    await expect(
      zombieHelper.connect(alice).changeDna(0, newDna),
    ).to.be.revertedWith("ZombieHelper: Zombie level is too low");

    await setZombieLevel(20n);
    await zombieHelper.connect(alice).changeDna(0, newDna);

    const [, dna] = await zombieHelper.zombies(0);
    expect(dna).to.equal(newDna);
  });

  it("prevents a non-owner from changing the name or DNA", async function () {
    await createZombie("AlphaZombie");
    await setZombieLevel(20n);

    await expect(
      zombieHelper.connect(bob).changeName(0, "StolenName"),
    ).to.be.revertedWith("ZombieHelper: Only owner can change name");

    await expect(
      zombieHelper.connect(bob).changeDna(0, 999n),
    ).to.be.revertedWith("ZombieHelper: Only owner can change DNA");
  });

  it("returns all zombie IDs owned by the requested address", async function () {
    await createZombie("AliceZombieOne");
    await zombieHelper.connect(alice).feedAndMultiply(0, 111n, "zombie");
    await zombieHelper.connect(bob).createRandomZombie("BobZombie");

    const aliceZombieIds = await zombieHelper.getZombiesByOwner(alice.address);
    expect(aliceZombieIds).to.deep.equal([0n, 1n]);
  });
});
