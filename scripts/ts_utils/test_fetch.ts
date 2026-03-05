import { fetchWithSsrFGuard } from "./upstream/openclaw/src/infra/net/fetch-guard.ts";

async function main() {
  try {
    const res = await fetchWithSsrFGuard({ url: "https://example.com" });
    console.log("Success:", res.response.status);
    await res.release();
  } catch (err) {
    console.error("Error:", err);
  }
}
main();
