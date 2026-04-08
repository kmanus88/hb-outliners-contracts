import { ethers } from "hardhat";
import * as fs from "fs";
import * as path from "path";

async function waitForNonce(provider: any, address: string, expectedNonce: number) {
    while (true) {
        const current = await provider.getTransactionCount(address, "latest");
        if (current >= expectedNonce) return;
        console.log(`  Waiting for nonce ${expectedNonce} (current: ${current})...`);
        await new Promise(r => setTimeout(r, 3000));
    }
}

async function main() {
    const [deployer] = await ethers.getSigners();
    console.log("Deploying with:", deployer.address);
    console.log("Balance:", ethers.formatEther(await ethers.provider.getBalance(deployer.address)), "ETH");

    const bridgeWallet = process.env.BRIDGE_WALLET_ADDRESS || deployer.address;
    console.log("Bridge wallet:", bridgeWallet);

    const startNonce = await ethers.provider.getTransactionCount(deployer.address, "latest");
    console.log("Starting nonce:", startNonce);

    // 1. Deploy HBUCKSToken
    console.log("\n--- Deploying HBUCKSToken (ERC-20) ---");
    const HBUCKSToken = await ethers.getContractFactory("HBUCKSToken");
    const hbucks = await HBUCKSToken.deploy(deployer.address);
    await hbucks.waitForDeployment();
    const hbucksAddr = await hbucks.getAddress();
    console.log("HBUCKSToken deployed to:", hbucksAddr);
    await waitForNonce(ethers.provider, deployer.address, startNonce + 1);

    // 2. Deploy HelbreathItems
    console.log("\n--- Deploying HelbreathItems (ERC-721) ---");
    const HelbreathItems = await ethers.getContractFactory("HelbreathItems");
    const items = await HelbreathItems.deploy(deployer.address, deployer.address);
    await items.waitForDeployment();
    const itemsAddr = await items.getAddress();
    console.log("HelbreathItems deployed to:", itemsAddr);
    await waitForNonce(ethers.provider, deployer.address, startNonce + 2);

    // 3. Deploy TeamVesting
    console.log("\n--- Deploying TeamVesting ---");
    const VESTING_DURATION = 180 * 24 * 60 * 60; // 180 days
    const TeamVesting = await ethers.getContractFactory("TeamVesting");
    const vesting = await TeamVesting.deploy(hbucksAddr, deployer.address, VESTING_DURATION);
    await vesting.waitForDeployment();
    const vestingAddr = await vesting.getAddress();
    console.log("TeamVesting deployed to:", vestingAddr);
    await waitForNonce(ethers.provider, deployer.address, startNonce + 3);

    // 4. Grant roles to bridge wallet
    console.log("\n--- Granting roles to bridge wallet ---");
    const BRIDGE_ROLE = ethers.keccak256(ethers.toUtf8Bytes("BRIDGE_ROLE"));
    const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));

    let tx = await hbucks.grantRole(BRIDGE_ROLE, bridgeWallet);
    await tx.wait();
    console.log("Granted BRIDGE_ROLE on HBUCKSToken to:", bridgeWallet);

    tx = await items.grantRole(MINTER_ROLE, bridgeWallet);
    await tx.wait();
    console.log("Granted MINTER_ROLE on HelbreathItems to:", bridgeWallet);

    tx = await items.grantRole(BRIDGE_ROLE, bridgeWallet);
    await tx.wait();
    console.log("Granted BRIDGE_ROLE on HelbreathItems to:", bridgeWallet);

    // 5. Save addresses
    const addresses = {
        network: (await ethers.provider.getNetwork()).name,
        chainId: Number((await ethers.provider.getNetwork()).chainId),
        deployer: deployer.address,
        bridgeWallet: bridgeWallet,
        contracts: {
            HBUCKSToken: hbucksAddr,
            HelbreathItems: itemsAddr,
            TeamVesting: vestingAddr,
        },
        deployedAt: new Date().toISOString(),
    };

    const outPath = path.join(__dirname, "deployed-addresses.json");
    fs.writeFileSync(outPath, JSON.stringify(addresses, null, 2));
    console.log("\nAddresses saved to:", outPath);
    console.log(JSON.stringify(addresses, null, 2));
}

main().catch((error) => {
    console.error(error);
    process.exitCode = 1;
});
