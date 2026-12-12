defmodule Mix.Tasks.Arcade.Pdp11.Release do
  @moduledoc """
  What the PDP-11 PC is built from, pinned by SHA-256: Paul Nankervis's
  PDP-11/70 emulator in JavaScript, at a commit of his own repository
  (`github.com/paulnank/pdp11-js`), its scripts copied unmodified; fzstd,
  which its disk loader uses for compressed images; and two of the disks his
  repository publishes — Unix V5 (RK0) and 2.11BSD (RP1) — unpacked from
  their `.zst` and checked again.

  Terms: four of the emulator's scripts say "This code may be used freely
  provided the original author name is acknowledged in any modified source
  code"; `vt52.js` and `bootcode.js`, parts of the same work by the same
  author, carry no notice of their own (the owner chose to ship them, read
  as covered by that statement, with the credit). Unix V5, and the Bell
  Labs code in 2.11BSD (derived from the 7th Edition), are free under
  Caldera's 2002 licence for UNIX Versions 1–7; Berkeley's code in 2.11BSD
  is under its BSD licence. The repository's other disks — DEC's RT-11,
  RSX-11, RSTS/E, XXDP and ULTRIX-11 — are not shipped: nothing in their
  owners' terms lets anyone share them. Its 2.9BSD disk holds only a root
  filesystem (no /usr), so it is left out too.

  No source archive ships: the emulator's scripts are their own source, the
  disks carry their systems' sources (Unix V5's /usr/sys, 2.11BSD's
  /usr/src), and the repository's archive holds DEC's disks as well.
  """

  @commit "605cc23eada3d831be54e537fe94307f1b80a85b"
  @raw "https://raw.githubusercontent.com/paulnank/pdp11-js/#{@commit}"

  @scripts [
    {"pdp11.js", "4ff5cd1139eac7a8651c09b7882d16593a6a8d3d1f99c859ea01e32575a0be82"},
    {"fpp.js", "aa52fa86d942d5af9236334e071639b59d32262fa1080b7ae227dcc3073a331a"},
    {"iopage.js", "69273f6a73a4a46352fd312319d7c8eb7733810c1a6c54a67e97fbf91f02e858"},
    {"vt52.js", "0858d0814e0ffabac116ba8bc7674125aad7eb0b50ef2b71f7d72d453b9f3700"},
    {"vt11.js", "a58fd922cc4881a6d2c17d530a98838c2492cae3dad4362920654afc6aa470a6"},
    {"bootcode.js", "a96063f88940d8b907d13a00562a31bb521e4c2bc3b667aebfbe4a745ead494e"}
  ]

  @fzstd %{
    version: "0.1.1",
    url: "https://unpkg.com/fzstd@0.1.1/umd/index.js",
    sha256: "fbea1c25c4413b620ca3f59e6037d9f6c675c5c7f690e4d660143188f686461d"
  }

  @disks [
    %{
      id: "bsd211",
      name: "2.11BSD",
      file: "rp1.dsk",
      zst_sha256: "7bb71a9971cf0f058a0648951e01cd0ba3292669059638f51f35a2ae697643c9",
      sha256: "9dbcecc3af3f390ae432296f25a39655949026b1130af5cbc887b7b07f002c9b"
    },
    %{
      id: "v5",
      name: "Unix V5",
      file: "rk0.dsk",
      zst_sha256: "a0bb0d21fab5e717178d12a7ef9d918c1007830127153903be43407b464ddf83",
      sha256: "24e009e48bba89eb4aecd01ccf48892d89f81dc7ca176f1ae2d322c271518bcc"
    }
  ]

  @doc "The emulator's commit, in its author's repository."
  @spec commit() :: String.t()
  def commit, do: @commit

  @doc "The emulator's scripts, in the order the page loads them after fzstd and bootcode."
  @spec scripts() :: [%{name: String.t(), url: String.t(), sha256: String.t()}]
  def scripts,
    do: for({name, sha} <- @scripts, do: %{name: name, url: "#{@raw}/#{name}", sha256: sha})

  @spec fzstd() :: %{version: String.t(), url: String.t(), sha256: String.t()}
  def fzstd, do: @fzstd

  @doc "The systems the PC boots, first the one it starts with."
  @spec disks() :: [map()]
  def disks, do: for(d <- @disks, do: Map.put(d, :url, "#{@raw}/media/#{d.file}.zst"))
end
