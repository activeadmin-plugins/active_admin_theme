# Browser test (headless Chrome): ActiveAdmin's comments on a show page are a
# panel of bubbles with the form below them, and the page objects still drive them.
require_relative "page_objects_helper"

class CommentsTest < PageObjectsTestCase
  ROOT = "#active-admin-comments-form".freeze
  COMMENT = "[data-test-comment-container]".freeze

  def open_comments(order_id)
    page.current_window.resize_to(1920, 1080)
    Pages::CommentedOrderShow.new.tap { |show| show.load(id: order_id) }.comments
  end

  def rect(selector)
    page.evaluate_script("document.querySelector(#{selector.to_json}).getBoundingClientRect().toJSON()")
  end

  def color(selector)
    page.evaluate_script("getComputedStyle(document.querySelector(#{selector.to_json})).color")
  end

  def test_the_panel_is_as_wide_as_the_other_panels_until_capped
    open_comments(2)
    assert_in_delta rect(".panel")["width"], rect(ROOT)["width"], 1
    assert_in_delta 960, rect("#{ROOT} textarea")["width"], 1
    page.execute_script("document.documentElement.style.setProperty('--aat-comments-max-width', '40rem')")
    assert_in_delta 640, rect(ROOT)["width"], 1
  end

  def test_the_form_comes_after_the_comments_for_the_eye_and_the_keyboard
    open_comments(2)
    assert_operator rect("#{ROOT} form")["top"], :>=, rect("#{COMMENT}:nth-of-type(4)")["bottom"]
    find("#{COMMENT}:nth-of-type(4) a[data-method=delete]").evaluate_script("this.focus()")
    page.driver.browser.keyboard.type(:Tab)
    assert_equal "comment[body]", page.evaluate_script("document.activeElement.name")
  end

  def test_a_long_comment_wraps_inside_its_bubble
    open_comments(3)
    page.current_window.resize_to(800, 900)
    assert_equal 0, page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")
    assert_equal 0, page.evaluate_script("Math.max(...[...document.querySelectorAll('#{COMMENT}')].map((e) => e.scrollWidth - e.clientWidth))")
  end

  def test_a_long_author_name_wraps_on_a_phone
    open_comments(2)
    page.current_window.resize_to(320, 900)
    page.execute_script("document.querySelector('#{COMMENT} a').textContent = 'a-very-long-mailbox-name.support@subdomain.example.com'")
    panel = rect(ROOT)
    assert_operator rect(COMMENT)["right"], :<=, panel["right"]
    assert_operator rect("#{COMMENT} a[data-method=delete]")["right"], :<=, panel["right"]
  end

  def test_the_text_box_grows_with_the_text
    open_comments(2)
    before = rect("#{ROOT} textarea")["height"]
    find("#{ROOT} textarea").set("line\n" * 8)
    assert_operator rect("#{ROOT} textarea")["height"], :>, before + 40
  end

  def test_the_count_line_shows_only_with_more_pages
    open_comments(2)
    assert_no_text(/Displaying/i)
    open_comments(3)
    assert_text(/Displaying comments 1.25 of 28/i)
    # An app's own paginator has other classes.
    page.execute_script("document.querySelector('#{ROOT} nav').outerHTML = '<ul class=\"pages\"><li>2</li></ul>'")
    assert_selector "#{ROOT} .pages", text: "2"
  end

  def test_the_delete_link_is_muted_until_hovered
    open_comments(2)
    link = "#{COMMENT} a[data-method=delete]"
    danger = page.evaluate_script("(e => { e.style.color = 'var(--aat-text-danger)'; document.body.append(e); const c = getComputedStyle(e).color; e.remove(); return c })(document.createElement('i'))")
    refute_equal danger, color(link)
    find(link, match: :first).hover
    assert_equal danger, color(link)
  end

  def test_an_order_without_comments_has_the_form
    comments = open_comments(1)
    assert_equal 0, comments.count
    assert_text "No comments yet."
    assert_selector "#{ROOT} textarea"
  end

  def test_the_page_objects_add_and_delete_a_comment
    comments = open_comments(2)
    assert_equal 2, comments.count
    assert_equal ["Customer 1", "Customer 2"], comments.authors
    comments.add("Refund approved")
    comments = Pages::CommentedOrderShow.new.comments
    assert_equal 3, comments.count
    assert_equal "Refund approved", comments.bodies.last
    comments.delete("Refund approved")
    assert Pages::CommentedOrderShow.new.comments.has_no_comment?("Refund approved")
    assert_equal 2, Pages::CommentedOrderShow.new.comments.count
  end
end
