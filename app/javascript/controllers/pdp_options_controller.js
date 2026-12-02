import { Controller } from "@hotwired/stimulus"

// Keeps the italic price-per-unit under each amount button right when a
// product has more than one option (e.g. strength and count): each button
// shows the unit price of the variant you'd get by picking it.
export default class extends Controller {
  static targets = ["optionType"]
  static values = { amount: Number, currency: String, discount: Number }

  connect() { this.refresh() }

  refresh() {
    // The legacy selector picks the variant on click; read state afterwards.
    requestAnimationFrame(() => this.updateUnitPrices())
  }

  updateUnitPrices() {
    const variants = [...this.element.querySelectorAll("[data-js='variant-radio']")]
    if (variants.length === 0) { this.updateCtaPrice(null); return }

    const selection = this.currentSelection()
    this.element.querySelectorAll("[data-unit-price-for]").forEach((label) => {
      const valueId = parseInt(label.dataset.unitPriceFor, 10)
      const input = this.element.querySelector(`input[data-option-index][value="${valueId}"]`)
      if (!input) return

      const index = parseInt(input.dataset.optionIndex, 10)
      const wanted = [...selection]
      wanted[index] = valueId
      const match = variants.find((radio) => radio.dataset.optionValueIds === JSON.stringify(wanted))
      if (match) label.textContent = match.dataset.unitPrice || ""
    })

    const checked = this.element.querySelector("[data-js='variant-radio']:checked")
    if (checked) window.dispatchEvent(new CustomEvent("pdp:variant-changed", { detail: { variantId: checked.value } }))
    this.updateCtaPrice(checked)
  }

  // "Add To Cart — $192.00": the selected option's price times the quantity.
  updateCtaPrice(checked) {
    const target = document.getElementById("cta_price")
    const amount = checked ? parseFloat(checked.dataset.amount) : this.amountValue
    const quantity = parseInt(this.element.querySelector("#quantity")?.value, 10) || 1
    if (!target || !amount) return

    // Subscribe & save takes the first-order discount off.
    const subscribing = this.element.querySelector("input[name='purchase_type'][value='subscription']")?.checked
    const factor = subscribing ? (100 - this.discountValue) / 100 : 1
    const format = new Intl.NumberFormat("en-US", { style: "currency", currency: this.currencyValue || "USD" })
    target.textContent = format.format(Math.round(amount * factor * quantity * 100) / 100)
  }

  currentSelection() {
    const selection = []
    for (let i = 0; this.element.querySelector(`[data-option-index="${i}"]`); i += 1) {
      const checked = this.element.querySelector(`[data-option-index="${i}"]:checked`)
      selection.push(checked ? parseInt(checked.value, 10) : null)
    }
    return selection
  }
}
