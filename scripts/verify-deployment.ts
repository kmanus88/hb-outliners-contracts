import { ethers } from "hardhat";

async function main() {
    const provider = ethers.provider;
    const wallet = "0x76423A48C109E11c82dEBb6A3c2C99A2bF24090f";
    const hbucks = "0xa0bB21bE948e6d2EdD8Fa104ea2f19e214ff1307";
    const items = "0x4740bE454CD1E29b770d7769d83c180343ADEa6e";
    const vesting = "0xD2fB5D21bC62f49306C786cC98e946125251Bca5";

    console.log("Wallet balance:", ethers.formatEther(await provider.getBalance(wallet)), "ETH");
    console.log("Wallet nonce:", await provider.getTransactionCount(wallet));
    console.log("HBUCKSToken code length:", (await provider.getCode(hbucks)).length);
    console.log("HelbreathItems code length:", (await provider.getCode(items)).length);
    console.log("TeamVesting code length:", (await provider.getCode(vesting)).length);

    const hbucksContract = await ethers.getContractAt("HBUCKSToken", hbucks);
    const BRIDGE_ROLE = ethers.keccak256(ethers.toUtf8Bytes("BRIDGE_ROLE"));
    const ADMIN_ROLE = "0x0000000000000000000000000000000000000000000000000000000000000000";
    console.log("HBUCKS hasRole(BRIDGE,wallet):", await hbucksContract.hasRole(BRIDGE_ROLE, wallet));
    console.log("HBUCKS hasRole(ADMIN,wallet):", await hbucksContract.hasRole(ADMIN_ROLE, wallet));
    console.log("HBUCKS totalSupply:", await hbucksContract.totalSupply());
    console.log("HBUCKS MAX_SUPPLY:", await hbucksContract.MAX_SUPPLY());

    const itemsContract = await ethers.getContractAt("HelbreathItems", items);
    const MINTER_ROLE = ethers.keccak256(ethers.toUtf8Bytes("MINTER_ROLE"));
    console.log("Items hasRole(MINTER,wallet):", await itemsContract.hasRole(MINTER_ROLE, wallet));
    console.log("Items hasRole(BRIDGE,wallet):", await itemsContract.hasRole(BRIDGE_ROLE, wallet));
    console.log("Items hasRole(ADMIN,wallet):", await itemsContract.hasRole(ADMIN_ROLE, wallet));
    console.log("Items mintFee:", ethers.formatEther(await itemsContract.mintFee()), "ETH");
    console.log("Items MIN_MINT_FEE:", ethers.formatEther(await itemsContract.MIN_MINT_FEE()), "ETH");
    console.log("Items MAX_MINT_FEE:", ethers.formatEther(await itemsContract.MAX_MINT_FEE()), "ETH");
    console.log("Items paused:", await itemsContract.paused());
}
main().catch(console.error);
