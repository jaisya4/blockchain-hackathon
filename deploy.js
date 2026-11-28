// Deploys MockUSDC (testnet only) + PayLink, then writes frontend/config.js and deployments.json.
const fs = require("fs");
const path = require("path");
const hre = require("hardhat");

async function main() {
  const [deployer] = await hre.ethers.getSigners();
  if (!deployer) throw new Error("No PRIVATE_KEY found. Copy .env.example to .env and fill it in.");
  const net = await hre.ethers.provider.getNetwork();
  console.log(`Deployer: ${deployer.address}  chainId: ${net.chainId}`);

  const bal = await hre.ethers.provider.getBalance(deployer.address);
  console.log(`Balance: ${hre.ethers.formatEther(bal)} AVAX`);
  if (bal === 0n) throw new Error("No AVAX. Get Fuji test AVAX from https://build.avax.network/console/primary-network/faucet");

  const usdc = await (await hre.ethers.getContractFactory("MockUSDC")).deploy();
  await usdc.waitForDeployment();
  const usdcAddr = await usdc.getAddress();
  console.log("MockUSDC:", usdcAddr);

  const pay = await (await hre.ethers.getContractFactory("PayLink")).deploy(deployer.address);
  await pay.waitForDeployment();
  const payAddr = await pay.getAddress();
  console.log("PayLink: ", payAddr);

  const explorer = net.chainId === 43113n ? "https://testnet.snowtrace.io" : "https://snowtrace.io";
  const info = { chainId: Number(net.chainId), paylink: payAddr, token: usdcAddr, explorer };
  fs.writeFileSync(path.join(__dirname, "../deployments.json"), JSON.stringify(info, null, 2));
  fs.writeFileSync(path.join(__dirname, "../frontend/config.js"), `window.PAYLINK_CONFIG = ${JSON.stringify(info, null, 2)};\n`);
  console.log(`\nView: ${explorer}/address/${payAddr}`);
  console.log("frontend/config.js updated. Run: npm run serve");
}

main().catch((e) => { console.error(e); process.exit(1); });
