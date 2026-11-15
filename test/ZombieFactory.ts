import { expect } from "chai";
import { network } from "hardhat";
import type { ZombieFactory } from "../types/ethers-contracts/ZombieFactory.js";

const { ethers } = await network.create();

describe("ZombieFactory", function () {
  let zombieFactory: ZombieFactory;
  let owner: Awaited<ReturnType<typeof ethers.getSigners>>[number];
  let alice: Awaited<ReturnType<typeof ethers.getSigners>>[number];
  let bob: Awaited<ReturnType<typeof ethers.getSigners>>[number];

  const ZOMBIE_NAME_1 = "AlphaZombie";
  const ZOMBIE_NAME_2 = "BetaZombie";

  // 每次测试前，部署一个全新的空合约
  beforeEach(async function () {
    [owner, alice, bob] = await ethers.getSigners();

    zombieFactory = (await ethers.deployContract("ZombieFactory")) as ZombieFactory;
  });

  describe("初始参数检查", function () {
    it("dnaDigits 和 dnaModulus 应该是 16 和 10^16", async function () {
      expect(await zombieFactory.dnaDigits()).to.equal(16n);
      expect(await zombieFactory.dnaModulus()).to.equal(10n ** 16n);
    });
  });

  describe("创建初始随机僵尸", function () {
    it("用户能够成功创建一只僵尸，并正确触发 NewZombie 事件", async function () {
      // Alice 账号去调用 createRandomZombie
      const tx = await zombieFactory.connect(alice).createRandomZombie(ZOMBIE_NAME_1);

      // 验证是否抛出了 NewZombie 事件，并且 DNA 在合法范围内
      await expect(tx)
        .to.emit(zombieFactory, "NewZombie")
        .withArgs(0, ZOMBIE_NAME_1, (dna: bigint) => {
          return dna >= 0n && dna < 10n ** 16n;
        });

      // 验证 Alice 的僵尸计数是否增加为 1
      expect(await zombieFactory.ownerZombieCount(alice.address)).to.equal(1n);

      // 验证 0 号僵尸是否属于 Alice
      expect(await zombieFactory.zombieToOwner(0)).to.equal(alice.address);
    });

    it("同一个用户如果试图创建第二只，会被拦截报错", async function () {
      await zombieFactory.connect(alice).createRandomZombie(ZOMBIE_NAME_1);

      // 再次创建应该触发 require 拦截并报错
      await expect(
        zombieFactory.connect(alice).createRandomZombie("AnotherZombie")
      ).to.be.revertedWith("ZombieFactory: player already has a zombie");
    });

    it("不同用户可以各自创建属于自己的僵尸", async function () {
      await zombieFactory.connect(alice).createRandomZombie(ZOMBIE_NAME_1);
      await zombieFactory.connect(bob).createRandomZombie(ZOMBIE_NAME_2);

      expect(await zombieFactory.ownerZombieCount(alice.address)).to.equal(1n);
      expect(await zombieFactory.ownerZombieCount(bob.address)).to.equal(1n);

      expect(await zombieFactory.zombieToOwner(0)).to.equal(alice.address);
      expect(await zombieFactory.zombieToOwner(1)).to.equal(bob.address);
    });
  });
});