const form = document.getElementById("staff-access");
form?.addEventListener("submit", async event => {
    event.preventDefault();
    const file = form.querySelector('[type="file"]').files[0];
    const shortcut = file?.size <= 4096 ? await file.text().catch(() => "") : "";
    const match = shortcut.match(/name="key" value="([A-F0-9]{64})"/);
    if (!match) {
        document.getElementById("staff-error").hidden = false;
        return;
    }
    form.elements.namedItem("key").value = match[1];
    form.submit();
});
