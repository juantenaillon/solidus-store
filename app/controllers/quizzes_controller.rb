# frozen_string_literal: true

# "Can't find what you're looking for?" quiz: three questions, then products
# that match the answers.
class QuizzesController < StoreController
  def show
    @quiz = build_quiz
  end

  def results
    @quiz = build_quiz
    return redirect_to(quiz_path) unless @quiz.answered?

    @matches = @quiz.recommendations
  end

  private

  def build_quiz
    Mood::Quiz.new(goal: params[:goal], format: params[:format], strength: params[:strength],
                   ship_state: current_ship_state_abbr)
  end
end
