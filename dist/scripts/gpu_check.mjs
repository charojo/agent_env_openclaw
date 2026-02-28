import { getLlama } from "node-llama-cpp";

async function test() {
    try {
        console.log("Checking llama-cpp GPU detection...");
        const llama = await getLlama();
        console.log("Llama instance created.");
        console.log("GPU detection result:", llama.gpu);
        console.log("Nvidia GPU detected:", llama.gpu === "vulkan" || llama.gpu === "cuda");
    } catch (e) {
        console.error("Error during GPU detection test:", e);
    }
}

test();
