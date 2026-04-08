import { ethers } from "hardhat";

async function main() {
    const [deployer] = await ethers.getSigners();
    const bridgeWallet = process.env.BRIDGE_WALLET_ADDRESS || deployer.address;

    const BRIDGE_ROLE = ethers.keccak256(ethers.toUtf8Bytes("BRIDGE_ROLE"));
    const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));

    const itemsAddr = "0x31519432A1E7995F30005D3d71DEfe0b4c30CA37";
    const items = await ethers.getContractAt("HelbreathItems", itemsAddr);

    console.log("Granting MINTER_ROLE on HelbreathItems to:", bridgeWallet);
    let tx = await items.grantRole(MINTER_ROLE, bridgeWallet);
    await tx.wait();
    console.log("MINTER_ROLE granted. TX:", tx.hash);

    console.log("Granting BRIDGE_ROLE on HelbreathItems to:", bridgeWallet);
    tx = await items.grantRole(BRIDGE_ROLE, bridgeWallet);
    await tx.wait();
    console.log("BRIDGE_ROLE granted. TX:", tx.hash);

    console.log("Done!");
}

main().catch((error) => {
    console.error(error);
    process.exitCode = 1;
});
