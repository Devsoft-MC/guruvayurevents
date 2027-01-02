// Native validation retains the whole form when the customer needs to correct it.
document.addEventListener("input", event => {
    const form = event.target.closest('form[action="/enquire/submit"]');
    if (!form) return;
    if (event.target.name === "service") form.querySelector('[name="service"]').setCustomValidity("");
    if (event.target.name === "phone") event.target.setCustomValidity("");
});
document.addEventListener("submit", event => {
    const form = event.target;
    if (!form.matches('form[action="/enquire/submit"]')) return;
    const ml = form.elements.namedItem("lang")?.value === "ml";
    const service = form.querySelector('[name="service"]');
    service.setCustomValidity(form.querySelector('[name="service"]:checked') ? "" : ml ? "ഒരു സേവനമെങ്കിലും തിരഞ്ഞെടുക്കൂ." : "Choose at least one service.");
    const phone = form.elements.namedItem("phone");
    const number = phone.value.trim();
    const digits = number.replace(/[^0-9]/g, "");
    const valid = /^\+?[\d ()-]+$/.test(number) && digits.length >= 7 && digits.length <= 15 && /[1-9]/.test(digits);
    phone.setCustomValidity(valid ? "" : ml ? "ശരിയായ ഫോൺ നമ്പർ നൽകൂ." : "Enter a phone number with 7 to 15 digits, including your country code.");
    if (!form.reportValidity()) event.preventDefault();
});

function updatePlan() {
    const plan = document.querySelector("#package");
    if (plan) plan.querySelector("output").textContent = plan.querySelectorAll("[name=choice]:checked").length;
    document.querySelectorAll(".preferences[data-service]").forEach(group => {
        const active = group.form.querySelector('[name=service][value="' + group.dataset.service + '"]').checked;
        group.hidden = group.disabled = !active;
    });
}
document.addEventListener("change", updatePlan);
window.addEventListener("pageshow", updatePlan);
document.addEventListener("DOMContentLoaded", () => {
    updatePlan();
    window.Blazor?.addEventListener("enhancedload", updatePlan);
});

// Pass only catalogue choices across languages. Contact details stay out of URLs.
document.addEventListener("click", event => {
    const link = event.target.closest("a.language");
    const form = document.querySelector('#package,form[action="/enquire/submit"]');
    if (!link || !form) return;
    const target = new URL(link.href);
    for (const key of ["choice", "service"]) {
        target.searchParams.delete(key);
        for (const input of form.querySelectorAll('[name="' + key + '"]:checked:enabled'))
            target.searchParams.append(key, input.value);
    }
    link.href = target.href;
});
