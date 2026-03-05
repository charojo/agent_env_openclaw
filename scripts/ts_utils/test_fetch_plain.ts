async function main() {
  try {
    const res = await fetch("https://example.com");
    console.log("Success:", res.status);
  } catch (err) {
    console.error("Error:", err);
  }
}
main();
