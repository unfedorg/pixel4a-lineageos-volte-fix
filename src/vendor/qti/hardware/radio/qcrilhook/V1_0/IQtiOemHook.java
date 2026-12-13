package vendor.qti.hardware.radio.qcrilhook.V1_0;
import java.util.ArrayList;
public interface IQtiOemHook {
    static IQtiOemHook getService(String serviceName) { return null; }
    void setCallback(IQtiOemHookResponse resp, IQtiOemHookIndication ind);
    void oemHookRawRequest(int serial, ArrayList<Byte> data);
}
