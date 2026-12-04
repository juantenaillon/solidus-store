import { Controller } from "@hotwired/stimulus"

// The filters sit inside a <details> so phones can fold them away. It renders
// open; on phones with no active filter an inline script in products/index
// folds it before the first paint, and this keeps it right after Turbo visits
// and when the window crosses the md breakpoint, from which it is always open
// (the summary button is hidden).
export default class extends Controller {
  static values = { active: Number }

  connect() {
    this.query = window.matchMedia("(min-width: 768px)")
    this.sync = () => { if (this.query.matches) this.element.open = true }
    if (!this.query.matches && this.activeValue === 0) this.element.open = false
    this.sync()
    this.query.addEventListener("change", this.sync)
  }

  disconnect() { this.query.removeEventListener("change", this.sync) }
}
