import { Controller } from "@hotwired/stimulus"

// − / + buttons around the quantity field on the product page.
export default class extends Controller {
  static targets = ["input", "decrement", "increment"]

  connect() { this.clamp() }

  increment() { this.set(this.value + 1) }

  decrement() { this.set(this.value - 1) }

  clamp() { this.set(this.value) }

  get value() { return parseInt(this.inputTarget.value, 10) || 1 }

  get min() { return parseInt(this.inputTarget.min, 10) || 1 }

  get max() { return parseInt(this.inputTarget.max, 10) || 99 }

  set(value) {
    const next = Math.min(Math.max(value, this.min), this.max)
    this.inputTarget.value = next
    this.decrementTarget.disabled = next <= this.min
    this.incrementTarget.disabled = next >= this.max
  }
}
