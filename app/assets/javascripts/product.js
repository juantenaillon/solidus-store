// Keeps the displayed price in sync with the selected variant. Images are
// handled by the carousel Stimulus controller (app/javascript/controllers).
window.addEventListener('DOMContentLoaded', () => {
  const radios = document.querySelectorAll("[data-js='variant-radio']");

  if (radios.length > 0) {
    const selectedRadio = document.querySelector("[data-js='variant-radio'][checked='checked']");
    if (selectedRadio) updateVariantPrice(selectedRadio);
  }

  radios.forEach(radio => {
    radio.addEventListener('click', () => updateVariantPrice(radio));
  });

  function updateVariantPrice(variant) {
    const variantPrice = variant.dataset.jsPrice;
    const target = document.querySelector("[data-js='price']");
    if (variantPrice && target) {
      target.innerHTML = variantPrice;
    }
  }
});
