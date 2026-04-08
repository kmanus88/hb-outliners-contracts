import { ethers } from "hardhat";
import * as fs from "fs";
import * as path from "path";

async function main() {
    const [deployer] = await ethers.getSigners();
    console.log("Withdrawing with:", deployer.address);

    const addressesPath = path.join(__dirname, "deployed-addresses.json");
    const addresses = JSON.parse(fs.readFileSync(addressesPath, "utf8"));
    const itemsAddr = addresses.contracts.HelbreathItems;
    console.log("HelbreathItems contract:", itemsAddr);

    const items = await ethers.getContractAt("HelbreathItems", itemsAddr);

    const contractBalance = await ethers.provider.getBalance(itemsAddr);
    const contractEth = ethers.formatEther(contractBalance);
    console.log("Contract balance:", contractEth, "ETH");

    if (contractBalance === 0n) {
        console.log("Nothing to withdraw. Exiting.");
        return;
    }

    const feeReceiver = await items.feeReceiver();
    console.log("Fee receiver:", feeReceiver);

    const beforeBal = await ethers.provider.getBalance(feeReceiver);
    console.log("Receiver balance before:", ethers.formatEther(beforeBal), "ETH");

    console.log("\nCalling withdrawFees()...");
    const tx = await items.withdrawFees();
    console.log("TX submitted:", tx.hash);
    await tx.wait();
    console.log("TX confirmed");

    const afterBal = await ethers.provider.getBalance(feeReceiver);
    console.log("Receiver balance after:", ethers.formatEther(afterBal), "ETH");
    console.log("Withdrawn:", ethers.formatEther(afterBal - beforeBal), "ETH (minus gas paid by sender)");
    console.log("\nView on BaseScan: https://basescan.org/tx/" + tx.hash);
}

main().catch((error) => {
    console.error(error);
    process.exitCode = 1;
});
