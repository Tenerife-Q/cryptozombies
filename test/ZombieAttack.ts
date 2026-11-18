import { expect } from "chai";
import { network } from "hardhat";
import type { MockKitty } from "../types/ethers-contracts/MockKitty.js";
import type { ZombieAttack } from "../types/ethers-contracts/ZombieAttack.js";

const { ethers, networkHelpers } = await network.create();

describe("ZombieAttack", function () {
  let zombieAttack: ZombieAttack;
  let mockKitty: MockKitty;
  let alice: Awaited<ReturnType<typeof ethers.getSigners>>[number];
  let bob: Awaited<ReturnType<typeof ethers.getSigners>>[number];

  beforeEach(async function () {
    [alice, bob] = await ethers.getSigners();
    zombieAttack =
      (await ethers.deployContract("ZombieAttack")) as ZombieAttack;
    mockKitty = (await ethers.deployContract("MockKitty")) as MockKitty;
  });

  async function createZombie(signer: typeof alice, name: string) {
    await zombieAttack.connect(signer).createRandomZombie(name);
  }

  async function setZombieLevel(zombieId: bigint, level: bigint) {
    const arraySlot = ethers.zeroPadValue(ethers.toBeHex(0n), 32);
    const baseSlot = ethers.getBigInt(ethers.keccak256(arraySlot));
    const staticFieldsSlot = baseSlot + zombieId * 4n + 2n;
    await networkHelpers.setStorageAt(
      await zombieAttack.getAddress(),
      ethers.toBeHex(staticFieldsSlot, 32),
      ethers.zeroPadValue(ethers.toBeHex(level), 32),
    );
  }

  async function findAttackTimestamp(
    attacker: typeof alice,
    expectVictory: boolean,
  ) {
    const start = BigInt(await networkHelpers.time.latest()) + 1n;
    const randNonce = 1n;

    for (let i = 0; i < 100; i++) {
      const timestamp = start + BigInt(i);
      const hash = ethers.solidityPackedKeccak256(
        ["uint256", "address", "uint256"],
        [timestamp, attacker.address, randNonce],
      );
      const rand = ethers.getBigInt(hash) % 100n;
      const isVictory = rand <= 70n;

      if (isVictory === expectVictory) {
        return timestamp;
      }
    }

    throw new Error("Could not find a deterministic attack timestamp");
  }

  it("rejects Bob attacking with Alice's zombie", async function () {
    await createZombie(alice, "AliceZombie");
    await createZombie(bob, "BobZombie");

    await expect(
      zombieAttack.connect(bob).attack(0, 1),
    ).to.be.revertedWith("ZombieAttack: Not your zombie");
  });

  it("updates both zombies win/loss counts and keeps battle totals constant", async function () {
    await createZombie(alice, "AliceZombie");
    await createZombie(bob, "BobZombie");

    const timestamp = await findAttackTimestamp(alice, true);
    await networkHelpers.time.setNextBlockTimestamp(timestamp);
    await zombieAttack.connect(alice).attack(0, 1);

    const [, , , , aliceWins, aliceLosses] =
      await zombieAttack.zombies(0);
    const [, , , , bobWins, bobLosses] =
      await zombieAttack.zombies(1);

    expect(aliceWins).to.equal(1n);
    expect(aliceLosses).to.equal(0n);
    expect(bobWins).to.equal(0n);
    expect(bobLosses).to.equal(1n);

    expect(aliceWins + aliceLosses).to.equal(1n);
    expect(bobWins + bobLosses).to.equal(1n);
  });

  it("raises the winner level and creates an infected offspring on victory", async function () {
    await createZombie(alice, "AliceZombie");
    await createZombie(bob, "BobZombie");

    const [, aliceDnaBefore] = await zombieAttack.zombies(0);
    const [, bobDna] = await zombieAttack.zombies(1);

    const timestamp = await findAttackTimestamp(alice, true);
    await networkHelpers.time.setNextBlockTimestamp(timestamp);
    await zombieAttack.connect(alice).attack(0, 1);

    const [, , aliceLevel, , aliceWins] =
      await zombieAttack.zombies(0);
    expect(aliceLevel).to.equal(2n);
    expect(aliceWins).to.equal(1n);
    expect(await zombieAttack.ownerZombieCount(alice.address)).to.equal(2n);

    const [offspringName, offspringDna] =
      await zombieAttack.zombies(2);
    expect(offspringName).to.equal("NoName");
    expect(offspringDna).to.equal((aliceDnaBefore + bobDna) / 2n);
  });

  it("updates counts correctly when Alice loses", async function () {
    await createZombie(alice, "AliceZombie");
    await createZombie(bob, "BobZombie");

    const timestamp = await findAttackTimestamp(alice, false);
    await networkHelpers.time.setNextBlockTimestamp(timestamp);
    await zombieAttack.connect(alice).attack(0, 1);

    const [, , , , aliceWins, aliceLosses] =
      await zombieAttack.zombies(0);
    const [, , , , bobWins, bobLosses] =
      await zombieAttack.zombies(1);

    expect(aliceWins).to.equal(0n);
    expect(aliceLosses).to.equal(1n);
    expect(bobWins).to.equal(1n);
    expect(bobLosses).to.equal(0n);
  });

  it("calls factory, feeding and helper methods through the full inheritance chain", async function () {
    await createZombie(alice, "InheritedAlice");
    expect(await zombieAttack.zombieToOwner(0)).to.equal(alice.address);

    await zombieAttack
      .connect(alice)
      .setKittyContractAddress(await mockKitty.getAddress());
    await zombieAttack.connect(alice).feedOnKitty(0, 7);
    expect(await zombieAttack.ownerZombieCount(alice.address)).to.equal(2n);

    await setZombieLevel(0n, 2n);
    await zombieAttack.connect(alice).changeName(0, "InheritedRenamed");

    const [name] = await zombieAttack.zombies(0);
    expect(name).to.equal("InheritedRenamed");
  });
});
