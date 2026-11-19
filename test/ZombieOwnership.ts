import { expect } from "chai";
import { network } from "hardhat";
import type { ZombieOwnership } from "../types/ethers-contracts/ZombieOwnership.sol/ZombieOwnership.js";

const { ethers, networkHelpers } = await network.create();

describe("ZombieOwnership", function () {
  let zombieOwnership: ZombieOwnership;
  let alice: Awaited<ReturnType<typeof ethers.getSigners>>[number];
  let bob: Awaited<ReturnType<typeof ethers.getSigners>>[number];
  let charlie: Awaited<ReturnType<typeof ethers.getSigners>>[number];

  beforeEach(async function () {
    [alice, bob, charlie] = await ethers.getSigners();
    zombieOwnership =
      (await ethers.deployContract("ZombieOwnership")) as ZombieOwnership;
  });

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
      if ((rand <= 70n) === expectVictory) {
        return timestamp;
      }
    }

    throw new Error("Could not find a deterministic attack timestamp");
  }

  it("returns correct balanceOf and ownerOf values", async function () {
    await zombieOwnership.connect(alice).createRandomZombie("AliceZombie");

    expect(await zombieOwnership.balanceOf(alice.address)).to.equal(1n);
    expect(await zombieOwnership.ownerOf(0)).to.equal(alice.address);
  });

  it("allows the owner to transfer a zombie directly", async function () {
    await zombieOwnership.connect(alice).createRandomZombie("AliceZombie");

    await expect(
      zombieOwnership.connect(alice).transferFrom(
        alice.address,
        bob.address,
        0,
      ),
    )
      .to.emit(zombieOwnership, "Transfer")
      .withArgs(alice.address, bob.address, 0);

    expect(await zombieOwnership.balanceOf(alice.address)).to.equal(0n);
    expect(await zombieOwnership.balanceOf(bob.address)).to.equal(1n);
    expect(await zombieOwnership.ownerOf(0)).to.equal(bob.address);
  });

  it("supports approve followed by authorized transferFrom", async function () {
    await zombieOwnership.connect(alice).createRandomZombie("AliceZombie");

    await expect(
      zombieOwnership.connect(alice).approve(bob.address, 0),
    )
      .to.emit(zombieOwnership, "Approval")
      .withArgs(alice.address, bob.address, 0);

    expect(await zombieOwnership.zombieApprovals(0)).to.equal(bob.address);

    await zombieOwnership
      .connect(bob)
      .transferFrom(alice.address, bob.address, 0);

    expect(await zombieOwnership.ownerOf(0)).to.equal(bob.address);
    expect(await zombieOwnership.zombieApprovals(0)).to.equal(
      ethers.ZeroAddress,
    );
  });

  it("rejects transfer by an address without owner or approval", async function () {
    await zombieOwnership.connect(alice).createRandomZombie("AliceZombie");

    await expect(
      zombieOwnership.connect(bob).transferFrom(
        alice.address,
        bob.address,
        0,
      ),
    ).to.be.revertedWith("ZombieOwnership: Not authorized");
  });

  it("supports create, attack, victory, and ERC721 transfer end to end", async function () {
    await zombieOwnership.connect(alice).createRandomZombie("AliceZombie");
    await zombieOwnership.connect(bob).createRandomZombie("BobZombie");

    const timestamp = await findAttackTimestamp(alice, true);
    await networkHelpers.time.setNextBlockTimestamp(timestamp);
    await zombieOwnership.connect(alice).attack(0, 1);

    expect(await zombieOwnership.ownerZombieCount(alice.address)).to.equal(2n);

    const [, , level] = await zombieOwnership.zombies(0);
    expect(level).to.equal(2n);

    await expect(
      zombieOwnership.connect(alice).transferFrom(
        alice.address,
        charlie.address,
        0,
      ),
    )
      .to.emit(zombieOwnership, "Transfer")
      .withArgs(alice.address, charlie.address, 0);

    expect(await zombieOwnership.ownerOf(0)).to.equal(charlie.address);
    expect(await zombieOwnership.balanceOf(alice.address)).to.equal(1n);
    expect(await zombieOwnership.balanceOf(charlie.address)).to.equal(1n);
  });
});
