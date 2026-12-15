import { expect } from "chai";
import { ethers } from "hardhat";
import { time, loadFixture } from "@nomicfoundation/hardhat-network-helpers";
async function fixture() {
  const [owner, alice, bob] = await ethers.getSigners();
  const token = await ethers.deployContract("TestToken");
  const vault = await ethers.deployContract("VestingVault", [await token.getAddress()]);
  await token.transfer(await vault.getAddress(), 1000000n);
  const start = (await time.latest()) + 100;
  await vault.createSchedule(alice.address, 1000, start, 200, 1000, true);
  return {owner, alice, bob, token, vault, start};
}
describe("VestingVault", function () {
  for (const [offset, expected] of [[-10,0],[199,0],[200,200],[500,500],[1000,1000],[5000,1000]]) {
    it("vested at " + offset, async () => {
      const {vault,start} = await loadFixture(fixture);
      await time.increaseTo(start+offset);
      expect(await vault.vestedAmount(1)).to.equal(expected);
    });
  }
  it("releases in installments to beneficiary even when called by another", async () => {
    const {vault,start,token,alice,bob} = await loadFixture(fixture);
    await time.setNextBlockTimestamp(start+500); await vault.connect(bob).release(1);
    expect(await token.balanceOf(alice.address)).to.equal(500);
    await time.setNextBlockTimestamp(start+1000); await vault.release(1);
    expect(await token.balanceOf(alice.address)).to.equal(1000);
    expect(await vault.totalAllocated()).to.equal(0);
    await expect(vault.release(1)).to.be.reverted;
  });
  for (const [offset, vested] of [[100,0],[500,500],[1000,1000]]) {
    it("revokes at " + offset + " and freezes", async () => {
      const {vault,start,token,owner,alice} = await loadFixture(fixture);
      const before = await token.balanceOf(owner.address);
      await time.setNextBlockTimestamp(start+offset); await vault.revoke(1);
      expect(await token.balanceOf(owner.address)).to.equal(before+BigInt(1000-vested));
      await time.increaseTo(start+5000);
      expect(await vault.vestedAmount(1)).to.equal(vested);
      if (vested) { await vault.release(1); expect(await token.balanceOf(alice.address)).to.equal(vested); }
      else await expect(vault.release(1)).to.be.reverted;
      expect(await vault.totalAllocated()).to.equal(0);
      await expect(vault.revoke(1)).to.be.reverted;
    });
  }
  it("rejects over-allocation", async () => {
    const {vault,alice,start} = await loadFixture(fixture);
    await expect(vault.createSchedule(alice.address,1000000,start,0,1000,true)).to.be.reverted;
  });
  it("enforces owner rights", async () => {
    const {vault,bob,start} = await loadFixture(fixture);
    await expect(vault.connect(bob).createSchedule(bob.address,1,start,0,1,true)).to.be.reverted;
    await expect(vault.connect(bob).revoke(1)).to.be.reverted;
    await expect(vault.connect(bob).withdrawUnallocated(bob.address)).to.be.reverted;
  });
  it("withdraws only surplus", async () => {
    const {vault,token,bob} = await loadFixture(fixture);
    await vault.withdrawUnallocated(bob.address);
    expect(await token.balanceOf(await vault.getAddress())).to.equal(1000);
    await expect(vault.withdrawUnallocated(bob.address)).to.be.reverted;
  });
  it("transfers schedule and preserves released amount", async () => {
    const {vault,alice,bob,start,token} = await loadFixture(fixture);
    await time.setNextBlockTimestamp(start+500); await vault.release(1);
    await expect(vault.connect(bob).transferSchedule(1,bob.address)).to.be.reverted;
    await vault.connect(alice).transferSchedule(1,bob.address);
    expect(await vault.schedulesOf(alice.address)).to.deep.equal([]);
    expect(await vault.schedulesOf(bob.address)).to.deep.equal([1n]);
    expect((await vault.schedules(1)).released).to.equal(500);
    await time.setNextBlockTimestamp(start+1000); await vault.release(1);
    expect(await token.balanceOf(bob.address)).to.equal(500);
  });
  it("rejects unknown IDs", async () => { const {vault}=await loadFixture(fixture); await expect(vault.vestedAmount(0)).to.be.reverted; await expect(vault.release(2)).to.be.reverted; });
  it("seeded randomized vesting property", async () => {
    const {vault,alice}=await loadFixture(fixture);
    let seed=42; const rand=()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed;};
    for(let i=0;i<40;i++) {
      const amount=BigInt(rand()%10000+1), duration=rand()%1000+3;
      const start=(await time.latest())+10;
      await vault.createSchedule(alice.address,amount,start,0,duration,false);
      const id=await vault.scheduleCount();
      await time.increaseTo(start+Math.floor(duration/3)); const a=await vault.vestedAmount(id);
      await time.increaseTo(start+Math.floor(duration*2/3)); const b=await vault.vestedAmount(id);
      expect(a<=b && b<=amount).to.equal(true);
      await time.increaseTo(start+duration); expect(await vault.vestedAmount(id)).to.equal(amount);
    }
  });
});
