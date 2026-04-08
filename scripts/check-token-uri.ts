import { ethers } from "hardhat";
async function main() {
    const tokenIds = [
        "289568370956757037003045654250144698901", // the one we have metadata for
    ];
    const items = await ethers.getContractAt("HelbreathItems", "0x31519432A1E7995F30005D3d71DEfe0b4c30CA37");
    for (const id of tokenIds) {
        try {
            const uri = await items.tokenURI(BigInt(id));
            const owner = await items.ownerOf(BigInt(id));
            console.log(`Token: ${id}`);
            console.log(`Owner: ${owner}`);
            console.log(`URI:   ${uri}`);
            console.log();
        } catch (e: any) {
            console.log(`Token ${id}: NOT FOUND (${e.shortMessage || e.message})`);
        }
    }

    // Also: list all NFTs ever minted by scanning Transfer events
    const filter = items.filters.Transfer(ethers.ZeroAddress, null);
    const currentBlock = await ethers.provider.getBlockNumber();
    const fromBlock = 44362200;
    console.log(`Scanning Transfer events from block ${fromBlock} to ${currentBlock}...`);
    const allMints: any[] = [];
    for (let from = fromBlock; from < currentBlock; from += 9999) {
        const to = Math.min(from + 9998, currentBlock);
        const events = await items.queryFilter(filter, from, to);
        allMints.push(...events);
    }
    console.log(`Found ${allMints.length} mint events:`);
    for (const e of allMints) {
        const tokenId = (e as any).args[2];
        try {
            const owner = await items.ownerOf(tokenId);
            const uri = await items.tokenURI(tokenId);
            console.log(`  ${tokenId.toString()}`);
            console.log(`    owner: ${owner}`);
            console.log(`    uri:   ${uri.substring(0, 100)}${uri.length > 100 ? "..." : ""}`);
        } catch {
            console.log(`  ${tokenId.toString()} (BURNED)`);
        }
    }
}
main().catch(e => { console.error(e); process.exitCode = 1; });
