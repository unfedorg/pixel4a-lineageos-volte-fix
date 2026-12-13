package vendor.qti.hardware.radio.qcrilhook.V1_0;
import java.util.ArrayList;
public interface IQtiOemHookIndication {
    void oemHookRawIndication(ArrayList<Byte> data);
    public static abstract class Stub implements IQtiOemHookIndication {
        public void oemHookRawIndication(ArrayList<Byte> data) {}
    }
}
