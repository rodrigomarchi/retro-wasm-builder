defmodule Mix.Tasks.Arcade.Reactos.SetupTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Arcade.Reactos.Setup

  @cd_menu """
  [FREELOADER]\r
  DefaultOS=LiveImg\r
  TimeOut=3\r
  \r
  [Operating Systems]\r
  Setup="ReactOS Setup (Text Mode)"\r
  LiveImg="ReactOS Live Environment (Graphics Mode)"\r
  """

  @installed_menu """
  [FREELOADER]
  TimeOut=0
  DefaultOS=ReactOS_KdSerial

  [Operating Systems]
  ReactOS="ReactOS"
  ReactOS_KdSerial="ReactOS (RosDbg)"
  """

  test "the boot CD starts Setup, not the live system, after a second" do
    menu = Setup.cd_menu(@cd_menu)

    assert menu =~ "DefaultOS=Setup\r\n"
    assert menu =~ "TimeOut=1\r\n"
    assert menu =~ ~s[Setup="ReactOS Setup (Text Mode)"]
  end

  # An unattended setup leaves the kernel debugger on COM1 as the default:
  # slower, and its log would fill the serial port the page never reads.
  test "the installed disk starts plain ReactOS at once, not the debugger" do
    menu = Setup.installed_menu(@installed_menu)

    assert menu =~ "DefaultOS=ReactOS\n"
    refute menu =~ "DefaultOS=ReactOS_KdSerial"
    assert menu =~ "TimeOut=0"
  end

  test "a menu without the key fails rather than boot something else" do
    assert_raise RuntimeError, ~r/DefaultOS/, fn -> Setup.installed_menu("[FREELOADER]\n") end
  end

  describe "the unattended setup file" do
    setup do
      %{inf: File.read!("priv/reactos/unattend.inf")}
    end

    test "is switched on and installs on the first disk, formatted, with its boot loader", %{
      inf: inf
    } do
      assert inf =~ ~s(Signature = "$ReactOS$")
      assert inf =~ "UnattendSetupEnabled = yes"
      assert inf =~ "DestinationDiskNumber = 0"
      assert inf =~ "AutoPartition = 1"
      assert inf =~ "FormatPartition=1"
      assert inf =~ "BootLoaderLocation=2"
    end

    test "names the PC after the platform, in English, and never downloads", %{inf: inf} do
      assert inf =~ ~s(FullName="RetroHexChat")
      assert inf =~ ~s(ComputerName="RETROHEXCHAT")
      assert inf =~ "LocaleID = 409"
      assert inf =~ "RappsDownload = no"
    end

    # The INF parser reads %...% as string keys: a batch variable in a
    # [GuiRunOnce] line is eaten before cmd.exe sees it.
    test "its first-logon command uses no batch variables and signals on COM2", %{inf: inf} do
      [_, run_once] = Regex.run(~r/\[GuiRunOnce\]\r\n(.+)\r\n/, inf)

      assert run_once =~ "RHCSTATE.CMD"
      assert run_once =~ "echo RHC-READY > COM2"
      assert run_once =~ "echo RHC-FLUSHED > COM2"
      assert run_once |> String.replace("%SystemRoot%", "") |> String.contains?("%") == false
    end

    test "has Windows line ends, as ReactOS's own", %{inf: inf} do
      refute inf =~ ~r/[^\r]\n/
    end
  end

  test "the one-time desktop script signals, deletes itself and closes" do
    script = File.read!("priv/reactos/RHCSTATE.CMD")

    assert script =~ ~s(del "%~f0" & echo RHC-DESKTOP > COM2 & exit)
    refute script =~ ~r/[^\r]\n/
  end
end
