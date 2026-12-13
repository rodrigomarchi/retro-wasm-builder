defmodule Mix.Tasks.Arcade.Dos.Packages do
  @moduledoc """
  The FreeDOS 1.4 packages on the DOS PC's C: drive, chosen in the discovery of
  2026-12-10 and checked one by one in v86 (what did not run was taken off,
  with the reason, in `excluded/0`): the base system, the Unix tools, archivers and utilities, the
  editors, the applications and graphical desktops, the free games, the light
  languages, Free Pascal and DJGPP.

  Each is a zip of the official FreeDOS 1.4 repository, pinned by SHA-256 (the
  repository as of 2026-12-10). `source` says where the source of its binaries
  is: `:own` when the zip carries a `SOURCE/` tree, `{:external, ids}` when it
  does not and DJGPP's own source archives (`Dos.Sources`) stand for it.

  `excluded/0` names the packages deliberately left off, with the reason:
  not free software, already in the Arcade, or of no use in this PC.
  """

  @repository "https://www.ibiblio.org/pub/micro/pc-stuff/freedos/files/repositories/1.4"

  @type package :: %{
          id: String.t(),
          group: String.t(),
          version: String.t(),
          layer: atom(),
          source: :own | {:external, [String.t()]},
          sha256: String.t()
        }

  @packages [
    %{
      id: "ambhelp",
      group: "base",
      version: "1.1.1",
      layer: :system,
      source: :own,
      sha256: "2571291d621e907e5002b616b9e09171692b8cc32324cd27038d75a7098443b6"
    },
    %{
      id: "attrib",
      group: "base",
      version: "2.1a",
      layer: :system,
      source: :own,
      sha256: "6a32c47d5319c11f1e748ab320d678704166f34d0cd6ef4b857fdaf182f4ed69"
    },
    %{
      id: "chkdsk",
      group: "base",
      version: "beta 0.9.2",
      layer: :system,
      source: :own,
      sha256: "58f83ac537798a313cd24566145f157ad513d9fbbbd6ef661021c40f146f4cd9"
    },
    %{
      id: "choice",
      group: "base",
      version: "4.4a",
      layer: :system,
      source: :own,
      sha256: "c64ce36b900feaf98741fb1e0a560106928926ab02e8158d403e5fee91edd8aa"
    },
    %{
      id: "comp",
      group: "base",
      version: "1.04a",
      layer: :system,
      source: :own,
      sha256: "937035db6aa77f5ed412cc9fd6b0ab6309e639d67f475c05928f08dc910dd9e5"
    },
    %{
      id: "cpidos",
      group: "base",
      version: "3.0a",
      layer: :system,
      source: :own,
      sha256: "02baf45c4173958be283602085ec560e2a7bebe31976b8dde9adebce06309c38"
    },
    %{
      id: "ctmouse",
      group: "base",
      version: "2.1b4",
      layer: :system,
      source: :own,
      sha256: "fd47069fb3d9559604dcaef34ca4f3705a7f2f2cff3e4b205e361b79f10a8200"
    },
    %{
      id: "debug",
      group: "base",
      version: "2.51",
      layer: :system,
      source: :own,
      sha256: "edece56e84709d23c745733bcd1fbd076b8a6ee2aea2e2bd814f9dd1ca9ca479"
    },
    %{
      id: "defrag",
      group: "base",
      version: "1.3.2a",
      layer: :system,
      source: :own,
      sha256: "4580084c7a7826b0a797cc598597499b9ead7aa5ea305342d3a5cdb65815a7e3"
    },
    %{
      id: "deltree",
      group: "base",
      version: "1.02g.mrlg",
      layer: :system,
      source: :own,
      sha256: "af3867c4c2c98369da497ecf50c9a6b45fea1fb5967e9333a3420d5dda5cc521"
    },
    %{
      id: "devload",
      group: "base",
      version: "3.25a",
      layer: :system,
      source: :own,
      sha256: "967b3882368b4b8a3505c945f02a238971b4dcf06d71cd727e2171f820173b7c"
    },
    %{
      id: "diskcomp",
      group: "base",
      version: "06jun2003",
      layer: :system,
      source: :own,
      sha256: "7196fcaaf498d6beee68ef5a6eaadef8615e1e6c30913808bc75729ff033c98d"
    },
    %{
      id: "diskcopy",
      group: "base",
      version: "beta 0.95",
      layer: :system,
      source: :own,
      sha256: "4f02114bb159a2e83c90c69ecdad20e9c9a02b34e72c04e73da3dbb72f894987"
    },
    %{
      id: "display",
      group: "base",
      version: "0.13d",
      layer: :system,
      source: :own,
      sha256: "1ae9498e8b4ba12db3fcf0d83fea0cb0fa4c44ee0a02ac5e1ee9a29700cca459"
    },
    %{
      id: "edit",
      group: "base",
      version: "0.9b",
      layer: :system,
      source: :own,
      sha256: "6fc7bb68283f22387d0d5f310bf0cfc40af37324ad6bea7a574b57287bbb9841"
    },
    %{
      id: "edlin",
      group: "base",
      version: "2.24",
      layer: :system,
      source: :own,
      sha256: "9db8a0b50bc4be5c2358cd0fa1fb6fc77342c6d5175a6b1084547c370e428f8a"
    },
    %{
      id: "exe2bin",
      group: "base",
      version: "1.5a",
      layer: :system,
      source: :own,
      sha256: "d7848a9bd26a717c88146e198b1dd173a6c9758221d72a5da2bd4c6c2151d511"
    },
    %{
      id: "fc",
      group: "base",
      version: "3.03a",
      layer: :system,
      source: :own,
      sha256: "bad0b8e74bd9c1d02c3065a2acbd1d4a54a0a7efa0771ce00700556bafa7d48a"
    },
    %{
      id: "fdapm",
      group: "base",
      version: "2009sep11",
      layer: :system,
      source: :own,
      sha256: "d4e8e05a170fc543327e194808bc0dfffdcb9b4fc5d7c0d51c8d612118373b2e"
    },
    %{
      id: "fdhelper",
      group: "base",
      version: "1.3.6",
      layer: :system,
      source: :own,
      sha256: "b5506647f6a51815be1b11562b2bf2097ab51bfc4aa3827217b86e518592a58c"
    },
    %{
      id: "fdisk",
      group: "base",
      version: "1.4.4",
      layer: :system,
      source: :own,
      sha256: "cda4d4dc2d3b25a10ac92d21e60bd510ab31c158920aaa0b7bdfad6cf37f2745"
    },
    %{
      id: "fdxms",
      group: "base",
      version: "0.94.Bananas",
      layer: :system,
      source: :own,
      sha256: "edb93771c8482edff5b4f2da175e60d9f3b882a64558d44fec0ab6cedfadc5d0"
    },
    %{
      id: "find",
      group: "base",
      version: "3.0b LFN",
      layer: :system,
      source: :own,
      sha256: "75dd5bf90821b9ecff67fad36d9da342e48bfb1073e1835e53c9bf560ac5099c"
    },
    %{
      id: "format",
      group: "base",
      version: "0.92a (pre-release)",
      layer: :system,
      source: :own,
      sha256: "9a92d833dae6f441f82bae50919f07f2abf57e34cbee8420ef26889c2124b5c2"
    },
    %{
      id: "freecom",
      group: "base",
      version: "0.86a",
      layer: :system,
      source: :own,
      sha256: "3a7cfa03cce242031926cd67b69e1fd030d1c27127885d927629945f3137b6f0"
    },
    %{
      id: "himemx",
      group: "base",
      version: "3.39",
      layer: :system,
      source: :own,
      sha256: "99b44e5bbb878105486e172675a460f645cdfb5a86cc1cf1e0e549fa31f29ce6"
    },
    %{
      id: "htmlhelp",
      group: "base",
      version: "1.1.1a",
      layer: :system,
      source: :own,
      sha256: "fe3a466befd36fcdb95d7c0e3f23e9d2223f6f5c8f8b196a9f7c8621ef507b0e"
    },
    %{
      id: "jemm",
      group: "base",
      version: "5.86",
      layer: :system,
      source: :own,
      sha256: "c67daebcd8f64e5977d1b2538a8c68d9ef8078cce6f9641f4469cc1b6dd96165"
    },
    %{
      id: "kernel",
      group: "base",
      version: "2043",
      layer: :system,
      source: :own,
      sha256: "43ed55fec6e795bb24e658302c7fae9eec9eb8dfeaba15734317b3f8302706d6"
    },
    %{
      id: "keyb",
      group: "base",
      version: "2.11",
      layer: :system,
      source: :own,
      sha256: "470a6c1f2a0710de37df25477ec81074b472cc81c340dd427ddebf1d54aa9ae4"
    },
    %{
      id: "keyb_lay",
      group: "base",
      version: "3.1a",
      layer: :system,
      source: :own,
      sha256: "861e58d4d88ffe2e21890e121b21415936062c8e3234e19d07f99cb390904067"
    },
    %{
      id: "label",
      group: "base",
      version: "1.5",
      layer: :system,
      source: :own,
      sha256: "1c91a8216c61fba449f4ee1b8aa9a0d064d1c52df52b0b85832cf5bd572271f4"
    },
    %{
      id: "mem",
      group: "base",
      version: "1.12",
      layer: :system,
      source: :own,
      sha256: "ec98eb5e7afa15f587e0f85f4a748611c398cbe88bf571b17e6341532b9b746d"
    },
    %{
      id: "mode",
      group: "base",
      version: "2015-11-25a",
      layer: :system,
      source: :own,
      sha256: "c92e07e9bea8f132437c542184c0cadc7fbabe3543174209c2799407ab671bdb"
    },
    %{
      id: "more",
      group: "base",
      version: "4.3a",
      layer: :system,
      source: :own,
      sha256: "a968c39b4de3a946f0d8e3138668991b97c328c8c95f2a380e249e6fd11da91e"
    },
    %{
      id: "move",
      group: "base",
      version: "3.5",
      layer: :system,
      source: :own,
      sha256: "6b1a090f5257d6dde2fc5536b03222f9c538b2500dc66757f9c640e0fc877c03"
    },
    %{
      id: "nansi",
      group: "base",
      version: "4.0d",
      layer: :system,
      source: :own,
      sha256: "5e17dfd767e9e4f93206da0cfcf17b03a36dd578417e6fc30a4135a311ac9c56"
    },
    %{
      id: "replace",
      group: "base",
      version: "1.2a",
      layer: :system,
      source: :own,
      sha256: "968d11e2d9f303431b9c818b25bf527079a4952ebc1a03122defd6bf3b89f691"
    },
    %{
      id: "samcfg",
      group: "base",
      version: "20110719a",
      layer: :system,
      source: :own,
      sha256: "0407bbd45e170a5fd5ce1d54fffbcb9f4e5dacc41c76e19814c2fa9f68bdbd9e"
    },
    %{
      id: "sort",
      group: "base",
      version: "1.5.1a",
      layer: :system,
      source: :own,
      sha256: "3c9ed55ef7425272c313431ac3e02605d1e9ce1ce1d8e32cefb575e36077d6cf"
    },
    %{
      id: "swsubst",
      group: "base",
      version: "3.2a",
      layer: :system,
      source: :own,
      sha256: "25b66347dc8ca47aaf52a0e4a4c6698f01925c66ccb8b0e5eeb773460706b7f6"
    },
    %{
      id: "tree",
      group: "base",
      version: "3.7.3",
      layer: :system,
      source: :own,
      sha256: "a3d11398d116654df293eccf6fbbcf543c799bced21f8045056a28cecccfa10b"
    },
    %{
      id: "undelete",
      group: "base",
      version: "2008a",
      layer: :system,
      source: :own,
      sha256: "e81cbcc4a7e04a4d7014984b30d484f2276dd6760369cc13a82afc447a6ceaff"
    },
    %{
      id: "xcopy",
      group: "base",
      version: "1.8b",
      layer: :system,
      source: :own,
      sha256: "d075f4e59c3c7008c0f4d8c0c8b5b2dd06210e7c4e0b53eec646db66f7e5ddaf"
    },
    %{
      id: "7zip",
      group: "archiver",
      version: "24.09+5",
      layer: :unix,
      source: :own,
      sha256: "8bc1e340b8dbcc2f4c0efbba91896808f968cc9fb91c60ed4b41422cb9079ef8"
    },
    %{
      id: "ambread",
      group: "tools",
      version: "20250827",
      layer: :unix,
      source: :own,
      sha256: "6bf759f63182634e6bc9ea228950cb49ef23b7e452546cd3fd74d141b62b88f7"
    },
    %{
      id: "ansimat",
      group: "util",
      version: "0.93a",
      layer: :unix,
      source: :own,
      sha256: "5fa474f8a2130c2f27433b795c7fbfd8db48cc61be35370d94e507464254559c"
    },
    %{
      id: "arj",
      group: "archiver",
      version: "2.78a",
      layer: :unix,
      source: :own,
      sha256: "70c6eb04162bab3928137fcfed0672af41291f2f6826cf61db5cae0aa9aa3e1e"
    },
    %{
      id: "b64",
      group: "util",
      version: "0.06R",
      layer: :unix,
      source: :own,
      sha256: "ad6453762ca37702f483c5339d0c00788f3e4c3a0d0f8c427cb6e1e8403aa9da"
    },
    %{
      id: "bz2",
      group: "archiver",
      version: "1.0.8a",
      layer: :unix,
      source: :own,
      sha256: "e191902f36bf529cef97eabd83004d050a874faa7c92a76a795dc92d592a1cbd"
    },
    %{
      id: "compute",
      group: "util",
      version: "1.2",
      layer: :unix,
      source: :own,
      sha256: "2aad743fcd1e07f3ed8fd4affe7916449fc5cad500d9c6892840993a3e3b56bc"
    },
    %{
      id: "cwsdpmi",
      group: "tools",
      version: "7a",
      layer: :unix,
      source: :own,
      sha256: "6ae65336f780e54dee889b5ac865992cf72738717aff5565ef84ccba3459e141"
    },
    %{
      id: "dog",
      group: "util",
      version: "0.8.5b",
      layer: :unix,
      source: :own,
      sha256: "d55b31f705f7b4fa97618d8917b366a6a4d1f3172d3feaa1ce37e151bf2b973b"
    },
    %{
      id: "dos32a",
      group: "util",
      version: "9.1.2a",
      layer: :unix,
      source: :own,
      sha256: "1cb89287703b3dad7ae279c18ae53ce4699fd33d685ddb7e7f46879d2fd953c1"
    },
    %{
      id: "dosview",
      group: "util",
      version: "1.7",
      layer: :unix,
      source: :own,
      sha256: "017ec6c80a4eb0acac27ed35990b5e8a776b055eee12ca132788d05bd0a9a29e"
    },
    %{
      id: "du",
      group: "unix",
      version: "1.0a",
      layer: :unix,
      source: :own,
      sha256: "cfaf8960e9493e99480d33008ba485f1f871cfd281bd6835b88e8e1e6636b714"
    },
    %{
      id: "fdbanner",
      group: "util",
      version: "1.1",
      layer: :unix,
      source: :own,
      sha256: "51d4ae13a3e1bb06eb05cc8b3e9ce8406349eebe806fd68fd9397cf10e2591c2"
    },
    %{
      id: "foxcalc",
      group: "util",
      version: "0.92a",
      layer: :unix,
      source: :own,
      sha256: "f06af765c4928ee6af81e4c712846bf71425f1ccb1f1c811e348bb4dccccd321"
    },
    %{
      id: "foxtype",
      group: "util",
      version: "0.16a",
      layer: :unix,
      source: :own,
      sha256: "16c7940a8e700eb3f0d0e20306ff37ac9f57eca2432814ed38d5bd9ddf82c45b"
    },
    %{
      id: "gifsicle",
      group: "util",
      version: "1.92a",
      layer: :unix,
      source: :own,
      sha256: "c4e3b58aa8cfce6c71784a46ce121a1de0e22420efff769b5c01a3dc1a4f6485"
    },
    %{
      id: "gnubc",
      group: "unix",
      version: "1.02a",
      layer: :unix,
      source: :own,
      sha256: "93b5b319cc7261992ea74ee01af739cc1c47539d52910ea57314f5939eba9db9"
    },
    %{
      id: "gnused",
      group: "unix",
      version: "4.2.2a",
      layer: :unix,
      source: :own,
      sha256: "47897cc3f4e4155e6cb5db650fa4ccef0d370eb601264ceb0eaadf4bddc2481d"
    },
    %{
      id: "grep",
      group: "unix",
      version: "2.0a",
      layer: :unix,
      source: :own,
      sha256: "32cf9391bd24e366337e731a6027421217d2255fa71f735984597debde78f5b0"
    },
    %{
      id: "gzip",
      group: "archiver",
      version: "1.2.4a",
      layer: :unix,
      source: :own,
      sha256: "d086eafc5bf021d6c7a96af7d9c33b34680fa24c293c3052791751329321e94f"
    },
    %{
      id: "head",
      group: "unix",
      version: "1.0a",
      layer: :unix,
      source: :own,
      sha256: "06ab5fcbeee6df169d633cb13e1437cbb0dabd5b420d7ec004ba2646ccd75e09"
    },
    %{
      id: "hexcomp",
      group: "util",
      version: "1.0.4a",
      layer: :unix,
      source: :own,
      sha256: "61310a375c2c94176e1ddfc99d096561b7731306dfd069c0595566a48192f4fa"
    },
    %{
      id: "less",
      group: "unix",
      version: "291a",
      layer: :unix,
      source: :own,
      sha256: "5a8e230decfc7ee9fa23e279355ee0f0c48a9cffb815a7635e6827f78aa6c03e"
    },
    %{
      id: "lzip",
      group: "archiver",
      version: "1.20",
      layer: :unix,
      source: :own,
      sha256: "3863d70912fbac7d1b98e14e6a249b9dcae78c7c9912c6c214255db34938e445"
    },
    %{
      id: "md5sum",
      group: "unix",
      version: "3.0a",
      layer: :unix,
      source: :own,
      sha256: "73cf96fae180477c825fcf3dfe6f1a3586ecbda8cc167eb14ccbe2c8e897079d"
    },
    %{
      id: "mysysinf",
      group: "util",
      version: "1.2",
      layer: :unix,
      source: :own,
      sha256: "2feba166128899451cc62b0def5f514b01437ce4d7b1474793f37bb46e78ac08"
    },
    %{
      id: "pdtree",
      group: "util",
      version: "1.02-1a",
      layer: :unix,
      source: :own,
      sha256: "38c2814ef07e55d43bb3a73c5643d007d0b7b1c54c9e224ada6846b26cf0603f"
    },
    %{
      id: "rcal",
      group: "util",
      version: "1.0.1",
      layer: :unix,
      source: :own,
      sha256: "48079e2c5ece14ace8c9d8802fb5347a83437ede692567a0f35134988a424ec5"
    },
    %{
      id: "sleep",
      group: "unix",
      version: "1.2",
      layer: :unix,
      source: :own,
      sha256: "779b6ccc08520ece4e19cb8a3c1c41d6fbd1e99df8f8196cbc4f5661e9c239cd"
    },
    %{
      id: "svarcom",
      group: "util",
      version: "2025.1",
      layer: :unix,
      source: :own,
      sha256: "3a9aa7b35af34b6eba0a42781801ef3a673e255d0d809d3cb24bbfd10c2c6241"
    },
    %{
      id: "tar",
      group: "archiver",
      version: "1.12",
      layer: :unix,
      source: :own,
      sha256: "d339581a6dc852ea7d6e64475ccd20338cd88233f402bdc9d2faf97510195df7"
    },
    %{
      id: "tee",
      group: "unix",
      version: "2.0.3a",
      layer: :unix,
      source: :own,
      sha256: "c1e392e1212f5431e359506a5d8b44fbc1087d17b1bfdc2a75ae8ae728da4de7"
    },
    %{
      id: "touch",
      group: "unix",
      version: "1.4.4a",
      layer: :unix,
      source: :own,
      sha256: "3826f5faa516feb70d92ec2d304829c789c1408c740ac37afa6ade2df88e6524"
    },
    %{
      id: "unrtf",
      group: "util",
      version: "0.21.5a",
      layer: :unix,
      source: :own,
      sha256: "10664a256b18aca0b045b192e5dd9badb73258ca07d245233e398bdd648565c0"
    },
    %{
      id: "unzip",
      group: "archiver",
      version: "6.00a",
      layer: :unix,
      source: :own,
      sha256: "da3960cf77a30b02d182b9a1fdf6ac1ded331834ca60fb10810edcae084c3628"
    },
    %{
      id: "v8power",
      group: "tools",
      version: "26-04-23",
      layer: :unix,
      source: :own,
      sha256: "6d0876a80822225b15c5e1cb6831cb32636b2581c3f4cf3d88ca9b543a6f3196"
    },
    %{
      id: "wcd",
      group: "util",
      version: "6.0.5",
      layer: :unix,
      source: :own,
      sha256: "e198dad32385e9e25b12f1931223773b836edc9c3b9fbc9f24e053ffc1f01b0d"
    },
    %{
      id: "which",
      group: "unix",
      version: "2.1a",
      layer: :unix,
      source: :own,
      sha256: "194f40650043f5583a378e103740c7b27dac1e5f2d3309da0af4e3ff1db44511"
    },
    %{
      id: "zdir",
      group: "util",
      version: "2.1b",
      layer: :unix,
      source: :own,
      sha256: "368665d4159e8bcee126809147d86f6f809a83063701f3f2a5cdeb5db49d332e"
    },
    %{
      id: "zip",
      group: "archiver",
      version: "3.0",
      layer: :unix,
      source: :own,
      sha256: "d5d313b1a2bb33432e9b8aed8628d84a5ec29f23db0cd1e9320197db3804f762"
    },
    %{
      id: "zoo",
      group: "archiver",
      version: "2.1b",
      layer: :unix,
      source: :own,
      sha256: "f343733dbff0b20b4760eddc9de1c4d20c8e3cdba40afb36703b860bf22cddc4"
    },
    %{
      id: "biew",
      group: "edit",
      version: "6.10a",
      layer: :editors,
      source: :own,
      sha256: "936f6095bfae2214415b7a660eb6c58947273395d63543e603d6108efb3e1ba1"
    },
    %{
      id: "blocek",
      group: "edit",
      version: "1.77b",
      layer: :editors,
      source: :own,
      sha256: "efbf93094d5cbdc5e8e83eb9b9c5a07ad1e598a26ffa90e44b7810aaf1a5a404"
    },
    %{
      id: "doshexed",
      group: "edit",
      version: "1.2g",
      layer: :editors,
      source: :own,
      sha256: "8779186fa4aac0a16eabab0d4c7b057e0a856c80a92e11b24e379629e2c865c6"
    },
    %{
      id: "e3",
      group: "edit",
      version: "2.7.1a",
      layer: :editors,
      source: :own,
      sha256: "83dd0810cff06bdafb20319292554c399575f871c8edc867eb318f0a94630abb"
    },
    %{
      id: "elvis",
      group: "edit",
      version: "2.2a",
      layer: :editors,
      source: :own,
      sha256: "8276b2fcd0ca2a27c015dfb87fa0df828289bdb6f005b670747461ef49d3ac89"
    },
    %{
      id: "fed",
      group: "edit",
      version: "2.24c",
      layer: :editors,
      source: :own,
      sha256: "3da0afe83869bc916ee331bd80abf549c846c3b52389ecaf703be3d4705bbc43"
    },
    %{
      id: "freemacs",
      group: "edit",
      version: "1.6h",
      layer: :editors,
      source: :own,
      sha256: "85f433d345592205d75e1371a4f4547dd0768b9d5425d831464126f23b967b87"
    },
    %{
      id: "mbedit",
      group: "edit",
      version: "8.64a",
      layer: :editors,
      source: :own,
      sha256: "6827ec660ba24a1f6603f22699cb7f100c6b33568b7110bdedb071b3bbd097b5"
    },
    %{
      id: "mined",
      group: "edit",
      version: "2022.27",
      layer: :editors,
      source: :own,
      sha256: "ba9c7fda6b61f8d8ce8976e7b2c9b67abdba70f12b7a1895b1d161750db9b3dd"
    },
    %{
      id: "msedit",
      group: "edit",
      version: "0.11a",
      layer: :editors,
      source: :own,
      sha256: "cf1d0a97b86316a9240626b2120fc3c94c37bea656ab662a87d899f4686dcfec"
    },
    %{
      id: "ospedit",
      group: "edit",
      version: "2.1.1a",
      layer: :editors,
      source: :own,
      sha256: "5ce768ae2a73789cc5a8adcaf82009a666440c0181f906f7bb9a5d392ba7188d"
    },
    %{
      id: "pico",
      group: "edit",
      version: "3.96a",
      layer: :editors,
      source: :own,
      sha256: "75cb7392065f3d1eacfbf6515919354afa69173266aea336cfa45117f0d63635"
    },
    %{
      id: "setedit",
      group: "edit",
      version: "0.5.4a",
      layer: :editors,
      source: :own,
      sha256: "f91dec0f6be184595251a9307a83f60fbd242d74285baf45f52859b04700fe68"
    },
    %{
      id: "tde",
      group: "edit",
      version: "5.1w",
      layer: :editors,
      source: :own,
      sha256: "2ad14cab77709ddfb9a7d5511f2a64717ed370609585941481b648a579ea1679"
    },
    %{
      id: "uhex",
      group: "edit",
      version: "1.0.4a",
      layer: :editors,
      source: :own,
      sha256: "d72e39957411d43d9a36974137bd325f64e133b8185e6969218f0b762076dca3"
    },
    %{
      id: "vim",
      group: "edit",
      version: "7.3a",
      layer: :editors,
      source: :own,
      sha256: "cbc82653fa1543936dff81c9b98f7f4d4e29d96fae0d38acf8054884b3c99cc6"
    },
    %{
      id: "doszip",
      group: "apps",
      version: "2.68",
      layer: :apps,
      source: :own,
      sha256: "d1dfa5f050e7282eafb4b8ceca9d1d445629e370994563285ef4cec67f554b37"
    },
    %{
      id: "fdshell",
      group: "apps",
      version: "0.10beta (rev B)",
      layer: :apps,
      source: :own,
      sha256: "c4e15aaa01588d1d2b7f0a0f8f64f078d5da74c0c3b83eca2b23bdc3906afd1e"
    },
    %{
      id: "fdtui",
      group: "apps",
      version: "0.8",
      layer: :apps,
      source: :own,
      sha256: "0cb0228c204e4d4f7a0bc22bfe422af768b02b1d503dc464881949ad6d592f3d"
    },
    %{
      id: "grafx2",
      group: "apps",
      version: "2.2",
      layer: :apps,
      source: :own,
      sha256: "fb3742af89d9702bd3d6758bc3744b554cf3437bb82dd3281d2d15da6af440e3"
    },
    %{
      id: "imgedit",
      group: "apps",
      version: "2024-08-06 alpha",
      layer: :apps,
      source: :own,
      sha256: "5bde6fa30f2922f0b7a31c946839f502f5234815584e376f6b5af0c9c026f9a3"
    },
    %{
      id: "opengem",
      group: "gui",
      version: "7-RC3a",
      layer: :apps,
      source: :own,
      sha256: "148836915236a0f3d9fbcd0dacb2375cf933ea9a4b844f15f9de7fee2c732231"
    },
    %{
      id: "pgme",
      group: "apps",
      version: "2024-07-24",
      layer: :apps,
      source: :own,
      sha256: "aa2a351dd0b5c7a1ece6562f07f3288f8f2e28cb61a72dbaeb11e5a57d444a99"
    },
    %{
      id: "blkdrop",
      group: "games",
      version: "0.2",
      layer: :games,
      source: :own,
      sha256: "af4670b67866db841292a8c52ba61334ea7745262e921f13ff814152d8387fcc"
    },
    %{
      id: "eliza",
      group: "games",
      version: "1.01a",
      layer: :games,
      source: :own,
      sha256: "cb1ddf8532becc8e7c2d1ba20cfaf3b75472c8ee9e69463729031044bf18439f"
    },
    %{
      id: "empong",
      group: "games",
      version: "0.92",
      layer: :games,
      source: :own,
      sha256: "143e1d37309cd6ee92be80c157b4641baeff32348638a9b792985164b116c0d4"
    },
    %{
      id: "fmines",
      group: "games",
      version: "1.00",
      layer: :games,
      source: :own,
      sha256: "4b41089a3822a99f260c967cb772874eaec764f2380cb23f72814aef58cd0987"
    },
    %{
      id: "gnuchess",
      group: "games",
      version: "4.0 patch 60",
      layer: :games,
      source: :own,
      sha256: "62f040ef7e8c3e86c6f71c81838a521a845662b4fb96c5053e4c2fa8c7ed1139"
    },
    %{
      id: "ivan",
      group: "games",
      version: "0.50",
      layer: :games,
      source: :own,
      sha256: "b261f6049d696e257882ef9281ed413eed4c0843d3fb3583d63539da64de3109"
    },
    %{
      id: "lincrawl",
      group: "games",
      version: "4.0.0b26",
      layer: :games,
      source: :own,
      sha256: "2ed0e387c74620b639cd7048b10ba3b787a5b6dc972114e130f20e90160ebab4"
    },
    %{
      id: "liquiwar",
      group: "games",
      version: "5.6.4",
      layer: :games,
      source: :own,
      sha256: "5ad1a6507883f9aacb0ad1914b7dbc266afc640f081797a0638e7e8de92f9ad9"
    },
    %{
      id: "mistral",
      group: "games",
      version: "1.1",
      layer: :games,
      source: :own,
      sha256: "1fce91050739b755f49aca9f1444785bed374b03b86f4440acb5ee00696c6511"
    },
    %{
      id: "nethack",
      group: "games",
      version: "3.6.7",
      layer: :games,
      source: :own,
      sha256: "79e3f4e0f84a391f6a3488ba9bbb251a581df60996c0bc29822da3afbb6b54c8"
    },
    %{
      id: "nge_nibb",
      group: "games",
      version: "0.1.0a",
      layer: :games,
      source: :own,
      sha256: "ab5fa34ac5157dbf7aceea18371da4f81be5cc725c8917c8e11bd2ca2e11255e"
    },
    %{
      id: "noudar",
      group: "games",
      version: "1.2",
      layer: :games,
      source: :own,
      sha256: "86faa9a6d27f847082e419ffe018f14bcd419e0c9720e005b64a04b4dbda52d1"
    },
    %{
      id: "qtetris",
      group: "games",
      version: "1.4.1a",
      layer: :games,
      source: :own,
      sha256: "2fafcdc5869375ee2233f32bd429c9710bf7afc91fb2eada56d994c491c22002"
    },
    %{
      id: "row4",
      group: "games",
      version: "2023-08-15",
      layer: :games,
      source: :own,
      sha256: "594d64331b18234dd5b09c4698dc543e2841565b4cf973784157eaf6830264c8"
    },
    %{
      id: "sayswho",
      group: "games",
      version: "v0.2",
      layer: :games,
      source: :own,
      sha256: "58af72f6f469921fe9362cd5bc1505da1d8278929a31e394efe5f26d9af13043"
    },
    %{
      id: "senet",
      group: "games",
      version: "1.0a",
      layer: :games,
      source: :own,
      sha256: "c672da413252e356341832519423c1e5efe16a6d79097dfc77d0c5ac78618100"
    },
    %{
      id: "smiley",
      group: "games",
      version: "2021-11-10 alpha",
      layer: :games,
      source: :own,
      sha256: "9e04025ff1f71cdd32426212cd5b1d292ecad4d72dd1b78aa2fc7a4d773dd617"
    },
    %{
      id: "sudoku86",
      group: "games",
      version: "1.0.3a",
      layer: :games,
      source: :own,
      sha256: "12c13caecd098748f5a8ace6667bbcacc333da209a70f26e49504fd11cb21eb3"
    },
    %{
      id: "vitetris",
      group: "games",
      version: "0.55a",
      layer: :games,
      source: :own,
      sha256: "53a0be1c42ae9f2cb3e501d9cbf5e4b9d1d829b934966e2ca0d6ab0486dd7843"
    },
    # Fixes Turbo Pascal 7's "Runtime error 200" on fast machines without touching
    # the program (Traffic Department 2192, Dos.Extras); FDAUTO.BAT loads it once.
    %{
      id: "tp7p5fix",
      group: "util",
      version: "1.04",
      layer: :games,
      source: :own,
      sha256: "648488c03f9fa24272c7ade13e24d1ae6b2cac018b900981945025519d3ffc1e"
    },
    # The Z-machine interpreter the Zork trilogy (Dos.Extras) runs on.
    %{
      id: "frotz",
      group: "emulator",
      version: "2.43a",
      layer: :games,
      source: :own,
      sha256: "cb5fd3a059f8a45a95afcee2588eb94e9adefb1e1ce7a672a9c7a01bc566ae27"
    },
    %{
      id: "zmiy",
      group: "games",
      version: "0.85.2a",
      layer: :games,
      source: :own,
      sha256: "bcfa0602568678a5180787ac19b064e62d131fc586fe67af9b567dddd0f4c464"
    },
    %{
      id: "bcc",
      group: "devel",
      version: "0.16.10a",
      layer: :languages,
      source: :own,
      sha256: "103e59309dc10ecd8d37001ba9bd4eec2e1315275353d6e34ea20e752d8f5c54"
    },
    %{
      id: "bwbasic",
      group: "devel",
      version: "3.30",
      layer: :languages,
      source: :own,
      sha256: "45a37e14e06d5dd2972a5799519148c119c1562523160b8a44c507f7fe6e2318"
    },
    %{
      id: "euphoria",
      group: "devel",
      version: "3.2.2",
      layer: :languages,
      source: :own,
      sha256: "a3d1085c2eba81f7070dc528a66e2178e68b1578a78209765a38f25d7e5b0f7d"
    },
    %{
      id: "fasm",
      group: "devel",
      version: "1.73.35",
      layer: :languages,
      source: :own,
      sha256: "27f347a47e9690ac8e30cec31414c1b34cf06611b0ca66865dbbc1e9c99c73e4"
    },
    %{
      id: "fbc",
      group: "devel",
      version: "1.10.1",
      layer: :languages,
      source: :own,
      sha256: "2eadc6d87d6e95fdaff8ba147c87f3a3eaf397cb3ca4fc48c40ffe24237b6328"
    },
    %{
      id: "fbc_help",
      group: "devel",
      version: "1.10.1",
      layer: :languages,
      source: :own,
      sha256: "4f643acd1fbcbfeadad32068b7cbeaa7c2fe74045e147a2d43f9868e5fb0d550"
    },
    %{
      id: "jwasm",
      group: "devel",
      version: "2.18",
      layer: :languages,
      source: :own,
      sha256: "71ed201142c1fdd6e4e25ea4670ed43ffa5f849bf4d9607906d5316bd533e3e7"
    },
    %{
      id: "ldebug",
      group: "devel",
      version: "release 10",
      layer: :languages,
      source: :own,
      sha256: "704e6ba2db16da8256c3f2354dec2020ba58fe0992c6ad8cbca96738546f521e"
    },
    %{
      id: "lua",
      group: "devel",
      version: "5.5.1",
      layer: :languages,
      source: :own,
      sha256: "ff640089921398182ee9b92aefa97662f90c279f8476234360643990e32361d5"
    },
    %{
      id: "nasm",
      group: "devel",
      version: "3.02",
      layer: :languages,
      source: :own,
      sha256: "f3497ec94f76b508a74904926a479cf33d75f6da332c432dfa72d5aaa2903cbe"
    },
    %{
      id: "regina",
      group: "devel",
      version: "3.97",
      layer: :languages,
      source: :own,
      sha256: "bb56d5dcaba028b5ba7da68dc2b0663020181d54ede10a43b716ee75140252fb"
    },
    %{
      id: "sqlite",
      group: "devel",
      version: "3.46.1r1",
      layer: :languages,
      source: :own,
      sha256: "0f3ad3ee1770e14499a04665a94ce9742171b95605877c1e9373fefa4fd63d20"
    },
    %{
      id: "tinyasm",
      group: "devel",
      version: "2020-11-27a",
      layer: :languages,
      source: :own,
      sha256: "7274ad15e3d5d06a4889123640cd947d66bf6cee29138505714ccf099afd4029"
    },
    %{
      id: "upx",
      group: "devel",
      version: "5.1.0",
      layer: :languages,
      source: :own,
      sha256: "bd3d1d030b86fc9b3feaf247d7b0f004529087fe78f21c36416619306041aba5"
    },
    %{
      id: "fpc",
      group: "devel",
      version: "3.2.2",
      layer: :pascal,
      source: :own,
      sha256: "a1aa1f6601b50d2b4f6e20d6d5946d9a6a1516dd140a48bfcbd16066fe525525"
    },
    %{
      id: "dj_bin",
      group: "devel",
      version: "2.21.1",
      layer: :djgpp,
      source: {:external, ["bnu2211s"]},
      sha256: "e57bf967f54fa9bacf0360d968759819c00706b42f9c9e1e9967334f832410e1"
    },
    %{
      id: "dj_faq",
      group: "devel",
      version: "2.30",
      layer: :djgpp,
      source: {:external, ["faq230s"]},
      sha256: "c07f947c21d1ca4a17f0ec27677d554ad21339cf59ec44f8507d4234047e2d6d"
    },
    %{
      id: "dj_gcc",
      group: "devel",
      version: "4.71",
      layer: :djgpp,
      source: {:external, ["gcc471s"]},
      sha256: "2c69d52652e8fd3cd43bdab5d9a5e4fadd1b59105ee546c8ebd45060d06cee2c"
    },
    %{
      id: "dj_gdb",
      group: "devel",
      version: "7.5",
      layer: :djgpp,
      source: {:external, ["gdb75s"]},
      sha256: "86bfb091bcd1921888b0688b40e9dccce8eab03e9fcfcbb012179e0417292ee2"
    },
    %{
      id: "dj_gpp",
      group: "devel",
      version: "4.71",
      layer: :djgpp,
      source: {:external, ["gcc471s"]},
      sha256: "827b10c6a9c896f9b99b544342c62b56aa2d567ffba792ec19fae90e06dc9004"
    },
    %{
      id: "dj_make",
      group: "devel",
      version: "3.79.1",
      layer: :djgpp,
      source: {:external, ["mak3791s"]},
      sha256: "e91283a1fd45143336cb11d3da981a5c7ce0c51413ad0c2e5883ca0ebc4c9770"
    },
    %{
      id: "dj_rhide",
      group: "devel",
      version: "1.5",
      layer: :djgpp,
      source: {:external, ["rhid15as"]},
      sha256: "1d742bfcdb75815d202efdc2e6b094ff62106dda36ed2a56d56d0109da038d30"
    },
    %{
      id: "dj_txinf",
      group: "devel",
      version: "4.12",
      layer: :djgpp,
      source: {:external, ["txi412s"]},
      sha256: "68190ba33e226bb5e13e43861f9f0583471f2816a4d63f875fb4b2864fd27007"
    },
    %{
      id: "djgpp",
      group: "devel",
      version: "2.03",
      layer: :djgpp,
      source: {:external, ["djlsr203"]},
      sha256: "f45bfe459ee3ab0377f1cafcf9c06e455d304fbd164b2e15028684e05e09a5f1"
    }
  ]

  @excluded %{
    "hangman" =>
      "every round stops with \"Illegal function call in module HANGMAN at address 1241:0745\" " <>
        "once a vocabulary is chosen (the package's own open bug: " <>
        "https://gitlab.com/FreeDOS/games/hangman/-/issues/1)",
    "kraptor" =>
      "garbled VESA graphics in v86 with SeaVGABIOS (modes set, picture striped; https://github.com/copy/v86/issues/1414)",
    "wing" =>
      "garbled VESA graphics in v86 with SeaVGABIOS (modes set, picture striped; https://github.com/copy/v86/issues/1414)",
    "vertigo" =>
      "garbled VESA graphics in v86 with SeaVGABIOS (modes set, picture striped; https://github.com/copy/v86/issues/1414)",
    "mirmagic" =>
      "garbled VESA graphics in v86 with SeaVGABIOS (modes set, picture striped; https://github.com/copy/v86/issues/1414)",
    "ewsnake" =>
      "garbled VESA graphics in v86 with SeaVGABIOS (modes set, picture striped; https://github.com/copy/v86/issues/1414)",
    "bolitare" =>
      "garbled VESA graphics in v86 with SeaVGABIOS (modes set, picture striped; https://github.com/copy/v86/issues/1414)",
    "seal" =>
      "garbled VESA graphics in v86 with SeaVGABIOS (modes set, picture striped; https://github.com/copy/v86/issues/1414)",
    "paint2" =>
      "garbled VESA graphics in v86 with SeaVGABIOS (modes set, picture striped; https://github.com/copy/v86/issues/1414)",
    "ozonegui" =>
      "garbled VESA graphics in v86 with SeaVGABIOS (modes set, picture striped; https://github.com/copy/v86/issues/1414)",
    "dn2" => "stops v86 at start: \"Unimplemented: #GP handler\" (a known v86 gap)",
    "dosdef" =>
      "reads only a joystick during play, which v86 does not emulate: it starts and cannot be played",
    "flpybird" =>
      "stops at start in v86 with \"Jemm386: exception 06\" (invalid opcode) once the mouse driver is loaded",
    "ev4de" =>
      "stops at start with \"Fatal error! Error code: 5\" in v86; no documentation of the code",
    "adplay" => "a music player with no free music to play; AdLib FM is not emulated by v86",
    "bladeenc" => "a music player with no free music to play; AdLib FM is not emulated by v86",
    "boom" => "DOOM: the Arcade already runs it",
    "cal" => "freeware: may be distributed, no right to modify",
    "dosmid" => "a music player with no free music to play; AdLib FM is not emulated by v86",
    "drmind" => "CC BY-ND: no derivatives",
    "freedoom" => "Freedoom: the Arcade already runs it",
    "kiloblas" => "freeware (Kiloblaster and Xargon licence)",
    "lame" => "a music player with no free music to play; AdLib FM is not emulated by v86",
    "lha" => "not free: its licence forbids binary-only distribution and limits commercial use",
    "magnetic" => "an emulator with no free ROMs to run is an empty shell",
    "meka" => "an emulator with no free ROMs to run is an empty shell",
    "memteste" => "freeware",
    "mines" => "an emulator with no free ROMs to run is an empty shell",
    "mplayer" => "a music player with no free music to play; AdLib FM is not emulated by v86",
    "nosefart" => "an emulator with no free ROMs to run is an empty shell",
    "opencp" => "a music player with no free music to play; AdLib FM is not emulated by v86",
    "perl" => "Perl: 34 MB for little use (D6)",
    "psrinvad" => "freeware (\"All Rights Reserved\", no charge), and a Space Invaders clone",
    "sbpmixer" => "a music player with no free music to play; AdLib FM is not emulated by v86",
    "simcoupe" => "an emulator with no free ROMs to run is an empty shell",
    "slowdown" => "freeware",
    "sneese" => "an emulator with no free ROMs to run is an empty shell",
    "tail" => "not free: commercial use needs the author's permission",
    "unrar" => "freeware (unRAR licence)",
    "usbdos" => "freeware",
    "vice" => "an emulator with no free ROMs to run is an empty shell",
    "watcomc" => "Open Watcom C and Fortran: 172 MB for little use (D6)",
    "watcomf" => "Open Watcom C and Fortran: 172 MB for little use (D6)",
    "z26" => "an emulator with no free ROMs to run is an empty shell",
    "zboy" => "an emulator with no free ROMs to run is an empty shell",
    "zsnes" => "an emulator with no free ROMs to run is an empty shell"
  }

  @spec all() :: [package()]
  def all, do: @packages

  @spec ids() :: [String.t()]
  def ids, do: Enum.map(@packages, & &1.id)

  @spec excluded() :: %{String.t() => String.t()}
  def excluded, do: @excluded

  @doc "The package's zip in the FreeDOS 1.4 repository."
  @spec url(package()) :: String.t()
  def url(%{group: group, id: id}), do: "#{@repository}/#{group}/#{id}.zip"
end
