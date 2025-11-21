require 'spec_helper'

RSpec.describe 'QuiltGraph.face_to_svg_string' do
  let(:all_vertices) do
    {
      0 => [10.0, 10.0],
      1 => [20.0, 10.0],
      2 => [20.0, 20.0],
      3 => [10.0, 20.0]
    }
  end

  it 'generates valid SVG for a simple square face' do
    face_vids = [0, 1, 2, 3]
    color = ChunkyPNG::Color.rgba(255, 0, 0, 255)

    svg = QuiltGraph.face_to_svg_string(face_vids, all_vertices, color)

    expect(svg).to include('<?xml version="1.0"')
    expect(svg).to include('<svg')
    expect(svg).to include('viewBox=')
    expect(svg).to include('<path')
    expect(svg).to include('fill="#ff0000"')
    expect(svg).to include('M 10.0 10.0 L 20.0 10.0 L 20.0 20.0 L 10.0 20.0 Z')
  end

  it 'returns empty SVG for empty face' do
    svg = QuiltGraph.face_to_svg_string([], all_vertices, nil)
    expect(svg).to eq('<svg />')
  end

  it 'returns empty SVG for single vertex' do
    svg = QuiltGraph.face_to_svg_string([0], all_vertices, nil)
    expect(svg).to eq('<svg />')
  end

  it 'handles missing vertices gracefully' do
    face_vids = [0, 99, 2]
    color = ChunkyPNG::Color.rgba(0, 255, 0, 255)

    svg = QuiltGraph.face_to_svg_string(face_vids, all_vertices, color)

    expect(svg).to include('<path')
    expect(svg).to include('M 10.0 10.0 L 20.0 20.0 Z')
  end

  it 'creates appropriate viewBox with padding' do
    face_vids = [0, 1]
    svg = QuiltGraph.face_to_svg_string(face_vids, all_vertices, nil)

    expect(svg).to match(/viewBox="0\.0 0\.0 \d+\.?\d* \d+\.?\d*"/)
  end

  it 'handles transparent color by using hex format' do
    face_vids = [0, 1, 2]
    color = ChunkyPNG::Color.rgba(100, 150, 200, 128)

    svg = QuiltGraph.face_to_svg_string(face_vids, all_vertices, color)

    expect(svg).to include('fill="#6496c8"')
  end

  it 'uses "none" for nil color' do
    face_vids = [0, 1, 2]

    svg = QuiltGraph.face_to_svg_string(face_vids, all_vertices, nil)

    expect(svg).to include('fill="none"')
  end
end
