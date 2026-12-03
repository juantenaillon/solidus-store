import { Controller } from "@hotwired/stimulus"

// A horizontally scrolling row of product cards: arrow buttons on desktop
// (swipe works natively), and on phones an edge fade plus a "Swipe for more"
// hint that disappear once the visitor has scrolled to the end.
export default class extends Controller {
  static targets = ["track", "prev", "next", "fade", "hint"]

  connect() { this.update() }

  prev() { this.scrollBy(-1) }

  next() { this.scrollBy(1) }

  scrollBy(direction) {
    this.trackTarget.scrollBy({ left: direction * this.trackTarget.clientWidth * 0.9, behavior: "smooth" })
  }

  update() {
    const track = this.trackTarget
    const atStart = track.scrollLeft <= 4
    const atEnd = track.scrollLeft + track.clientWidth >= track.scrollWidth - 4
    if (this.hasPrevTarget) this.prevTarget.disabled = atStart
    if (this.hasNextTarget) this.nextTarget.disabled = atEnd
    if (this.hasFadeTarget) this.fadeTarget.classList.toggle("opacity-0", atEnd)
    if (this.hasHintTarget) this.hintTarget.classList.toggle("opacity-0", atEnd)
  }
}
