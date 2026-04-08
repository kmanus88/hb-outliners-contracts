import { HardhatUserConfig } from "hardhat/config";
import "@nomicfoundation/hardhat-toolbox";
import * as dotenv from "dotenv";

dotenv.config();

const DEPLOYER_KEY = process.env.DEPLOYER_PRIVATE_KEY || "0x0000000000000000000000000000000000000000000000000000000000000001";

const config: HardhatUserConfig = {
    paths: {
        sources: "./src",
        tests: "./test",
        cache: "./cache",
        artifacts: "./artifacts",
    },
    solidity: {
        version: "0.8.26",
        settings: {
            optimizer: { enabled: true, runs: 200 },
            evmVersion: "cancun",
        },
    },
    networks: {
        "base-mainnet": {
            url: "https://mainnet.base.org",
            chainId: 8453,
            accounts: [DEPLOYER_KEY],
        },
    },
    etherscan: {
        apiKey: process.env.BASESCAN_API_KEY || "",
    },
    sourcify: {
        enabled: true,
    },
};

export default config;
