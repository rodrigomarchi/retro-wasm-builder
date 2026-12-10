defmodule Mix.Tasks.Arcade.Dos.SourceIndexTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Dos.SourceIndex

  @entries [
    %{
      file: "grafx2.zip",
      what: "FreeDOS package grafx2 2.2 (its SOURCE/ tree inside)",
      sha256: "ab12"
    },
    %{
      file: "gcc471s.zip",
      what: "DJGPP source of GCC 4.7.1 (for dj_gcc, dj_gpp)",
      sha256: "cd34"
    },
    %{file: "seabios-rel-1.16.2.tar.gz", what: "SeaBIOS rel-1.16.2, as built", sha256: "ef56"}
  ]

  test "links every archive, says what it is and gives its SHA-256" do
    html = SourceIndex.html(@entries)

    for %{file: file, what: what, sha256: sha} <- @entries do
      assert html =~ ~s(<a href="#{file}">#{file}</a>)
      assert html =~ what
      assert html =~ sha
    end
  end

  test "is a page of its own, with a way back to the licences" do
    html = SourceIndex.html(@entries)

    assert html =~ "<!DOCTYPE html>"
    assert html =~ ~s(href="../../licenses/freedos.txt")
  end

  test "escapes what it prints" do
    html = SourceIndex.html([%{file: "a&b.zip", what: "<x>", sha256: "00"}])

    assert html =~ "a&amp;b.zip"
    assert html =~ "&lt;x&gt;"
  end
end
