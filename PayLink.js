const { expect } = require("chai");
const { ethers } = require("hardhat");
const { time } = require("@nomicfoundation/hardhat-network-helpers");

describe("PayLink", () => {
  let usdc, pay, owner, payee, payer, other;
  const AMOUNT = 100n * 10n ** 6n;

  beforeEach(async () => {
    [owner, payee, payer, other] = await ethers.getSigners();
    usdc = await (await ethers.getContractFactory("MockUSDC")).deploy();
    pay = await (await ethers.getContractFactory("PayLink")).deploy(owner.address);
    await usdc.connect(payer).faucet();
    await usdc.connect(payer).approve(await pay.getAddress(), AMOUNT * 2n);
  });

  const make = async (allowed = ethers.ZeroAddress) => {
    const deadline = (await time.latest()) + 7 * 86400;
    await pay.connect(payee).create(await usdc.getAddress(), AMOUNT, deadline, "Logo design", allowed);
  };

  it("runs the happy path and takes a 0.5% fee", async () => {
    await make();
    await pay.connect(payer).fund(0);
    await pay.connect(payer).release(0);
    expect(await usdc.balanceOf(payee.address)).to.equal(AMOUNT - AMOUNT / 200n);
    expect(await usdc.balanceOf(owner.address)).to.equal(AMOUNT / 200n);
  });

  it("lets the payer reclaim only after the deadline", async () => {
    await make();
    await pay.connect(payer).fund(0);
    await expect(pay.connect(payer).refund(0)).to.be.revertedWith("not allowed yet");
    await time.increase(8 * 86400);
    await pay.connect(payer).refund(0);
    expect(await usdc.balanceOf(payer.address)).to.equal(1000n * 10n ** 6n);
  });

  it("lets the payee refund early", async () => {
    await make();
    await pay.connect(payer).fund(0);
    await pay.connect(payee).refund(0);
    expect(await usdc.balanceOf(payer.address)).to.equal(1000n * 10n ** 6n);
  });

  it("restricts who can fund and release", async () => {
    await make(payer.address);
    await expect(pay.connect(other).fund(0)).to.be.revertedWith("payer not allowed");
    await pay.connect(payer).fund(0);
    await expect(pay.connect(payee).release(0)).to.be.revertedWith("only payer");
  });

  it("prevents double funding and funding cancelled requests", async () => {
    await make();
    await pay.connect(payer).fund(0);
    await expect(pay.connect(payer).fund(0)).to.be.revertedWith("not open");
    await make();
    await pay.connect(payee).cancel(1);
    await expect(pay.connect(payer).fund(1)).to.be.revertedWith("not open");
  });

  it("caps the fee at 1%", async () => {
    await expect(pay.setFee(101, owner.address)).to.be.revertedWith("fee too high");
  });
});
