import vendor.qti.hardware.radio.qcrilhook.V1_0.*;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.util.ArrayList;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;

/**
 * Selects and activates a Qualcomm modem MBN config via IQtiOemHook (oemhook0).
 * Usage: MbnSwitch <40-char-sha1-hex-id>
 */
public class MbnSwitch {
    static CountDownLatch respLatch;
    static int lastErr = -1;

    static byte[] hexToBytes(String s) {
        byte[] b = new byte[s.length() / 2];
        for (int i = 0; i < b.length; i++) {
            b[i] = (byte) Integer.parseInt(s.substring(2 * i, 2 * i + 2), 16);
        }
        return b;
    }

    static ArrayList<Byte> buildReq(int reqId, byte[] payload) {
        int plen = payload == null ? 0 : payload.length;
        ByteBuffer bb = ByteBuffer.allocate(16 + plen).order(ByteOrder.LITTLE_ENDIAN);
        bb.put("QOEMHOOK".getBytes());
        bb.putInt(reqId);
        bb.putInt(plen);
        if (payload != null) {
            bb.put(payload);
        }
        ArrayList<Byte> list = new ArrayList<>(16 + plen);
        for (byte b : bb.array()) {
            list.add(b);
        }
        return list;
    }

    static void sendSync(IQtiOemHook hook, int serial, int reqId, byte[] payload, String name) throws Exception {
        respLatch = new CountDownLatch(1);
        lastErr = -1;
        hook.oemHookRawRequest(serial, buildReq(reqId, payload));
        boolean ok = respLatch.await(5, TimeUnit.SECONDS);
        System.out.println(name + ": ok=" + ok + " err=" + lastErr);
    }

    public static void main(String[] args) throws Exception {
        if (args.length < 1) {
            System.out.println("Usage: MbnSwitch <40-char-hex-id>");
            System.exit(1);
        }
        byte[] id = hexToBytes(args[0]);
        IQtiOemHook hook = IQtiOemHook.getService("oemhook0");
        IQtiOemHookResponse resp = new IQtiOemHookResponse.Stub() {
            @Override
            public void oemHookRawResponse(int serial, int error, ArrayList<Byte> data) {
                lastErr = error;
                if (respLatch != null) {
                    respLatch.countDown();
                }
            }
        };
        IQtiOemHookIndication ind = new IQtiOemHookIndication.Stub() {
            @Override
            public void oemHookRawIndication(ArrayList<Byte> data) {}
        };
        hook.setCallback(resp, ind);

        // 1. QCRIL_EVT_HOOK_SET_MODEM_TEST_MODE / PDC SEL_CONFIG (524320):
        //    subMask (1B) = 1, configType (4B) = 0 (SW), configId (20B)
        ByteBuffer sel = ByteBuffer.allocate(5 + id.length).order(ByteOrder.LITTLE_ENDIAN);
        sel.put((byte) 1);
        sel.putInt(0);
        sel.put(id);
        sendSync(hook, 1, 524320, sel.array(), "SEL_CONFIG");

        Thread.sleep(500);

        // 2. PDC ACT_CONFIGS (524338):
        //    subMask (1B) = 1, configType (4B) = 0 (SW)
        ByteBuffer act = ByteBuffer.allocate(5).order(ByteOrder.LITTLE_ENDIAN);
        act.put((byte) 1);
        act.putInt(0);
        sendSync(hook, 2, 524338, act.array(), "ACT_CONFIGS");

        Thread.sleep(1000);
        System.exit(0);
    }
}
