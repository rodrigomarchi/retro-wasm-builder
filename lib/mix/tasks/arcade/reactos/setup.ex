defmodule Mix.Tasks.Arcade.Reactos.Setup do
  @moduledoc """
  How the ReactOS PC's hard disk is made without anyone at the keyboard:

  1. The official boot CD, remastered (`xorriso`, replaying its own El Torito
     boot record) with three changes: `priv/reactos/unattend.inf` as
     `/i386/unattend.inf` (ReactOS's unattended setup, the way its own test
     CD runs), its boot menu starting Setup at once instead of the live
     system, and `priv/reactos/RHCSTATE.CMD` in `/rhc`.
  2. `scripts/reactos_install.mjs` runs Setup in v86 on an empty disk: text
     mode, a reboot, the graphical stage, a reboot, the first logon, whose
     command (`[GuiRunOnce]`) signals on COM2 when the disk is safe to keep.
  3. The installed disk's boot menu (`C:\\freeldr.ini`), whose default after
     an unattended setup is the kernel debugger on COM1, is set to plain
     ReactOS.

  The pure parts (the two boot menus) are separate from the steps that drive
  `xorriso`, `node` and mtools.
  """

  @priv "priv/reactos"
  # The installed disk's FAT partition starts at 1 MiB (Setup aligns it so).
  @partition "@@1M"
  # A Setup run takes about two and a half minutes; one that hangs at the
  # loader (seen once in v86) is tried again.
  @install_minutes 15
  @install_attempts 3

  @doc "The boot CD's menu: Setup by default, after one second."
  @spec cd_menu(String.t()) :: String.t()
  def cd_menu(ini) do
    ini
    |> set_key("DefaultOS", "Setup")
    |> set_key("TimeOut", "1")
  end

  @doc "The installed disk's menu: plain ReactOS, at once."
  @spec installed_menu(String.t()) :: String.t()
  def installed_menu(ini) do
    ini
    |> set_key("DefaultOS", "ReactOS")
    |> set_key("TimeOut", "0")
  end

  defp set_key(ini, key, value) do
    pattern = ~r/^#{key}=[^\r\n]*/m

    if Regex.match?(pattern, ini),
      do: Regex.replace(pattern, ini, "#{key}=#{value}"),
      else: raise("#{key} is not in the boot menu")
  end

  @doc "Write the remastered CD `out` from the official `iso`, using `work` for its files."
  @spec remaster!(String.t(), String.t(), String.t()) :: :ok
  def remaster!(iso, out, work) do
    File.mkdir_p!(work)
    menu = Path.join(work, "freeldr.ini")
    cmd!("xorriso", ["-osirrox", "on", "-indev", iso, "-extract", "/freeldr.ini", menu])
    File.chmod!(menu, 0o644)
    File.write!(menu, cd_menu(File.read!(menu)))

    rhc = Path.join(work, "rhc")
    File.rm_rf!(rhc)
    File.mkdir_p!(rhc)
    File.cp!(Path.join(@priv, "RHCSTATE.CMD"), Path.join(rhc, "RHCSTATE.CMD"))

    File.rm_rf!(out)

    cmd!("xorriso", [
      "-indev",
      iso,
      "-outdev",
      out,
      "-boot_image",
      "any",
      "replay",
      "-map",
      Path.join(@priv, "unattend.inf"),
      "/i386/unattend.inf",
      "-map",
      menu,
      "/freeldr.ini",
      "-map",
      rhc,
      "/rhc"
    ])
  end

  @doc """
  Install ReactOS from the remastered `cd` onto a new disk image `out` of
  `size_mb`, with the engine in `engine_dir`, then set its boot menu.
  """
  @spec install!(String.t(), String.t(), String.t(), pos_integer()) :: :ok
  def install!(engine_dir, cd, out, size_mb) do
    attempt!(engine_dir, cd, out, size_mb, 1)
    menu = Path.join(Path.dirname(out), "installed-freeldr.ini")
    cmd!("mcopy", ["-o", "-i", out <> @partition, "::/freeldr.ini", menu])
    File.write!(menu, installed_menu(File.read!(menu)))
    cmd!("mcopy", ["-o", "-i", out <> @partition, menu, "::/freeldr.ini"])
  end

  defp attempt!(engine_dir, cd, out, size_mb, attempt) do
    args = [
      "scripts/reactos_install.mjs",
      "--engine",
      engine_dir,
      "--cd",
      cd,
      "--out",
      out,
      "--size-mb",
      Integer.to_string(size_mb),
      "--timeout",
      Integer.to_string(@install_minutes * 60)
    ]

    case System.cmd("node", args, stderr_to_stdout: true) do
      {_log, 0} ->
        :ok

      {log, _code} when attempt < @install_attempts ->
        IO.puts("  Setup did not finish (attempt #{attempt}), trying again:\n" <> tail(log))
        attempt!(engine_dir, cd, out, size_mb, attempt + 1)

      {log, code} ->
        raise "ReactOS Setup failed #{@install_attempts} times (node exit #{code}):\n" <>
                tail(log)
    end
  end

  defp tail(log), do: log |> String.split("\n") |> Enum.take(-15) |> Enum.join("\n")

  defp cmd!(command, args) do
    case System.cmd(command, args, stderr_to_stdout: true) do
      {_, 0} -> :ok
      {out, code} -> raise "#{command} failed (exit #{code}):\n#{out}"
    end
  end
end
