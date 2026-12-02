import { Controller } from "@hotwired/stimulus"

// Product image carousel: swipe or scroll the track (CSS scroll-snap), use the
// arrows or keyboard, or tap a thumbnail. Jumps to a variant's first image
// when the visitor picks that variant.
export default class extends Controller {
  static targets = ["track", "slide", "thumb", "prev", "next", "status"]

  connect() {
    this.index = 0
    this.onVariant = (event) => this.showVariant(event.detail.variantId)
    window.addEventListener("pdp:variant-changed", this.onVariant)
    this.update()
  }

  disconnect() { window.removeEventListener("pdp:variant-changed", this.onVariant) }

  prev() { this.go(this.index - 1) }

  next() { this.go(this.index + 1) }

  select(event) { this.go(parseInt(event.currentTarget.dataset.index, 10)) }

  keydown(event) {
    if (event.key === "ArrowLeft") { event.preventDefault(); this.prev() }
    if (event.key === "ArrowRight") { event.preventDefault(); this.next() }
  }

  // Called while the track scrolls (swipes included).
  scrolled() {
    const width = this.trackTarget.clientWidth || 1
    const index = Math.round(this.trackTarget.scrollLeft / width)
    if (index !== this.index) { this.index = index; this.update() }
  }

  go(index) {
    const last = this.slideTargets.length - 1
    this.index = Math.min(Math.max(index, 0), last)
    this.trackTarget.scrollTo({ left: this.index * this.trackTarget.clientWidth, behavior: "smooth" })
    this.update()
  }

  showVariant(variantId) {
    const index = this.slideTargets.findIndex((slide) => slide.dataset.variantId === String(variantId))
    if (index >= 0) this.go(index)
  }

  update() {
    const count = this.slideTargets.length
    this.thumbTargets.forEach((thumb, i) => {
      thumb.setAttribute("aria-current", i === this.index ? "true" : "false")
    })
    if (this.hasPrevTarget) this.prevTarget.disabled = this.index <= 0
    if (this.hasNextTarget) this.nextTarget.disabled = this.index >= count - 1
    if (this.hasStatusTarget) this.statusTarget.textContent = `${this.index + 1} / ${count}`
  }
}
