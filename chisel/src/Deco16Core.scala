import chisel3._
import net.gamebub.framework.Core
import net.gamebub.framework.interface._

class Deco16Core extends Module with Core {
  val decoFramePeriod = 1.0 / 58.0
  val (displayClockMin, _) = ClocksV0.getClockDisplayHz(decoFramePeriod)

  val io = IO(new Bundle {
    val clocks = new ClocksV0(
      clockSystemHz = 48_000_000,
      clockDisplayHz = displayClockMin,
      clockSpiHz = 192_000_000
    )
    val video = new VideoV0(
      videoWidth = 256,
      videoHeight = 240,
      colorDepthR = 5,
      colorDepthG = 5,
      colorDepthB = 5,
      framePeriod = decoFramePeriod
    )
    val host  = new HostV0()
    val audio = new AudioV0()
    val input = new InputBasicV0()
    val sdram = new SdramV0(chips = 2)
    val sram  = new SramV0()
  })

  bindExtModule("deco16_gamebub_top", io)
}
