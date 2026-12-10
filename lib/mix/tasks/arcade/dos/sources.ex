defmodule Mix.Tasks.Arcade.Dos.Sources do
  @moduledoc """
  The source archives for the binaries whose FreeDOS package carries none: the
  nine DJGPP packages. FreeDOS's own `dj_gsrc` is GCC 12.2.0's source, while the
  `dj_gcc` binaries are GCC 4.7.1, so it is not their corresponding source.

  Each archive here is DJGPP's own source zip of the exact release, from
  DJGPP's archive at delorie.com, pinned by SHA-256. Each carries its proof: a
  file of the official binary zip of the same release and its SHA-256, which is
  also the hash of that file in the FreeDOS package. Every file the two zips
  have in common was compared on 2026-12-10 and all were identical (for
  RHIDE, release 1.5a; release 1.5 differs).
  """

  @base "https://www.delorie.com/pub/djgpp"

  @sources [
    %{
      id: "djlsr203",
      url: "#{@base}/deleted/v2/djlsr203.zip",
      sha256: "fb2199a8cfbf6cb63b8b54637fbdf6d6741e829fbaa3882f99f34b8a5a41abe0",
      proof: %{
        binary_zip: "djdev203.zip",
        file: "lib/libc.a",
        sha256: "b0b58c3f4d5a7121ba8a374623167d65286646be5672fcedee08431bab66ffb0"
      }
    },
    %{
      id: "bnu2211s",
      url: "#{@base}/deleted/v2gnu/bnu2211s.zip",
      sha256: "82c68a1ab27986df98abc3fbb7aeae3f018784360fd3840639ba5dbe62046f52",
      proof: %{
        binary_zip: "bnu2211b.zip",
        file: "bin/as.exe",
        sha256: "7db5f0ed9e333db1215a77894e86d81223388c730182a3c870081c271beff2f0"
      }
    },
    %{
      id: "gcc471s",
      url: "#{@base}/deleted/v2gnu/gcc471s.zip",
      sha256: "b93db3140d4769cba7dd692d988cca3785e315631bc7ec08a4720098029211df",
      proof: %{
        binary_zip: "gcc471b.zip",
        file: "bin/gcc.exe",
        sha256: "b424a67d76332e049b8b6d7426118089512fb5e740a6b4b4ca543d1ed75d1518"
      }
    },
    %{
      id: "gdb75s",
      url: "#{@base}/deleted/v2gnu/gdb75s.zip",
      sha256: "44ba31d9316b67c7db99cfa0dc811e5ca0a0cd32725a31d11f9f508415ff5b0e",
      proof: %{
        binary_zip: "gdb75b.zip",
        file: "bin/gdb.exe",
        sha256: "56af2d58cabcc4eb027d0dc7f10b997392302f1d5f7974bdd2cb8c2b22cbc7e9"
      }
    },
    %{
      id: "mak3791s",
      url: "#{@base}/deleted/v2gnu/mak3791s.zip",
      sha256: "60052830b4a08f22486cc106ad49eafa836b9efac951a5f0a518da26fff322c9",
      proof: %{
        binary_zip: "mak3791b.zip",
        file: "bin/make.exe",
        sha256: "36f7ff71fdc0c1c89a6213dcf38ed9cc148f238a7640854d539843438a051a0f"
      }
    },
    %{
      id: "rhid15as",
      url: "#{@base}/current/v2apps/rhid15as.zip",
      sha256: "ed80f7e98e567a4a6963f17ed519df7c4ac5bc4a9e0d7dabc6efe67e7ed556d8",
      proof: %{
        binary_zip: "rhid15ab.zip",
        file: "bin/rhide.exe",
        sha256: "0b928c659cae7c22ee200b1bbb72805367ec1229dcd7a92c86d1be8d5954e2aa"
      }
    },
    %{
      id: "txi412s",
      url: "#{@base}/deleted/v2gnu/txi412s.zip",
      sha256: "b803714634aea1eb9e37ee80847a07bb993c8c7c7f05e883b2125f0ac836f8b9",
      proof: %{
        binary_zip: "txi412b.zip",
        file: "bin/makeinfo.exe",
        sha256: "da59d13a85784b3f3e8f919eded6f31926610d40780f3397c22f4107d38ef68c"
      }
    },
    %{
      id: "faq230s",
      url: "#{@base}/current/v2/faq230s.zip",
      sha256: "0e0750a5246bb8af1c811fe8e05a0ebb0c127ba21e0a6c6eda3cbad37ab144ad",
      proof: %{
        binary_zip: "faq230b.zip",
        file: "info/djgppfaq.info",
        sha256: "f7d8d16b7a8f84fc1b29b2ac9010b1915ed1b4f117094aef97f30453b92a5e99"
      }
    }
  ]

  @spec all() :: [map()]
  def all, do: @sources

  @spec ids() :: [String.t()]
  def ids, do: Enum.map(@sources, & &1.id)
end
