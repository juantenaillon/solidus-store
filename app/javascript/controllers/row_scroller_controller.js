import { Controller } from "@hotwired/stimulus"

// Arrow buttons for a horizontally scrolling row of product cards (swipe works natively).
export default class extends Controller {
  static targets = ["track", "prev", "next"]

  connect() { this.update() }

  prev() { this.scrollBy(-1) }

  next() { this.scrollBy(1) }

  scrollBy(direction) {
    this.trackTarget.scrollBy({ left: direction * this.trackTarget.clientWidth * 0.9, behavior: "smooth" })
  }

  update() {
    if (!this.hasPrevTarget) return
    const track = this.trackTarget
    this.prevTarget.disabled = track.scrollLeft <= 4
    this.nextTarget.disabled = track.scrollLeft + track.clientWidth >= track.scrollWidth - 4
  }
}
