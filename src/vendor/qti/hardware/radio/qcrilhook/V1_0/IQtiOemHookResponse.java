package vendor.qti.hardware.radio.qcrilhook.V1_0;
import java.util.ArrayList;
public interface IQtiOemHookResponse {
    void oemHookRawResponse(int serial, int error, ArrayList<Byte> data);
    public static abstract class Stub implements IQtiOemHookResponse {
        public void oemHookRawResponse(int serial, int error, ArrayList<Byte> data) {}
    }
}
