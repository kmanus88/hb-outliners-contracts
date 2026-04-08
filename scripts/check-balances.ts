import { ethers } from "hardhat";
async function main() {
    const wallet = "0x7d9BB888AAB176CD08EFe83653C26986AaF3dbF0";
    const contract = "0x31519432A1E7995F30005D3d71DEfe0b4c30CA37";
    const wbal = await ethers.provider.getBalance(wallet);
    const cbal = await ethers.provider.getBalance(contract);
    console.log("Wallet balance:", ethers.formatEther(wbal), "ETH");
    console.log("Contract balance:", ethers.formatEther(cbal), "ETH");
}
main().catch(e => { console.error(e); process.exitCode = 1; });
