import { Controller } from "@hotwired/stimulus"

// Shows the quiz one question at a time. Picking an answer moves to the next
// question; answering the last one submits. Without JavaScript every question
// shows at once with a submit button.
export default class extends Controller {
  static targets = ["step", "progress", "back", "next", "submit", "form"]

  connect() {
    const firstUnanswered = this.stepTargets.findIndex((step) => !step.querySelector("input:checked"))
    this.show(firstUnanswered === -1 ? 0 : firstUnanswered)
  }

  answer(event) {
    const index = this.stepTargets.indexOf(event.target.closest("fieldset"))
    if (index < this.stepTargets.length - 1) {
      setTimeout(() => this.show(index + 1), 150)
    } else {
      this.formTarget.requestSubmit()
    }
  }

  // Going back shows the earlier answer; "Next" moves on without changing it.
  next() {
    this.show(Math.min(this.current + 1, this.stepTargets.length - 1))
  }

  back() {
    this.show(Math.max(this.current - 1, 0))
  }

  show(index) {
    this.current = index
    this.stepTargets.forEach((step, i) => { step.hidden = i !== index })
    this.progressTarget.style.width = `${Math.round(((index + 1) / this.stepTargets.length) * 100)}%`
    this.backTarget.classList.toggle("hidden", index === 0)
    const last = index === this.stepTargets.length - 1
    const answered = !!this.stepTargets[index].querySelector("input:checked")
    this.submitTarget.classList.toggle("hidden", !last)
    this.nextTarget.classList.toggle("hidden", last || !answered)
    if (index > 0) this.stepTargets[index].querySelector("legend")?.focus({ preventScroll: true })
  }
}
