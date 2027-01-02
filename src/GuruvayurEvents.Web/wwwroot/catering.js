// Each booking form uses the date and party size from the last availability search.
document.addEventListener("input", event => {
    const search = event.target.closest(".catering-shop .catalogue-search");
    if (!search) return;
    const { arrival, guests } = search.elements;
    search.classList.toggle("changed", arrival.value !== arrival.defaultValue || guests.value !== guests.defaultValue);
});
