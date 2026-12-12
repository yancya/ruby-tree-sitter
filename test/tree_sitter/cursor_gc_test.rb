# frozen_string_literal: true

require_relative '../test_helper'
require 'weakref'

class CursorGCTest < Minitest::Test
  def setup
    @language = TreeSitter.lang('ruby')
    @parser = TreeSitter::Parser.new
    @parser.language = @language
  end

  def root
    @parser.parse_string(nil, 'foo').root_node
  end

  def assert_retained
    # Drop the creating stack before GC so temporary arguments cannot keep the inputs alive.
    cursor, *refs = Thread.new { yield }.value
    GC.start
    refs.each { |ref| assert ref.weakref_alive?, 'cursor input was collected' }
    cursor
  end

  def test_tree_cursor
    cursor = assert_retained do
      node = root
      [TreeSitter::TreeCursor.new(node), WeakRef.new(node)]
    end
    assert_equal :program, cursor.current_node.type
  end

  def test_tree_cursor_copy_and_reset
    cursor = assert_retained do
      node = root
      original = TreeSitter::TreeCursor.new(root)
      original.reset(node)
      [original.copy, WeakRef.new(node)]
    end
    assert_equal :program, cursor.current_node.type
  end

  def test_tree_cursor_reset_to
    cursor = assert_retained do
      node = root
      target = TreeSitter::TreeCursor.new(root)
      target.reset_to(TreeSitter::TreeCursor.new(node))
      [target, WeakRef.new(node)]
    end
    assert_equal :program, cursor.current_node.type
  end

  def test_query_cursor
    [TreeSitter::QueryCursor, TreeSitter::QueryCursor.new].each do |receiver|
      cursor = assert_retained do
        node = root
        query = TreeSitter::Query.new(@language, '(identifier) @name')
        [receiver.exec(query, node), WeakRef.new(query), WeakRef.new(node)]
      end
      assert_equal 1, cursor.next_match.capture_count
    end
  end
end
