import android.os.IBinder;
import android.os.PersistableBundle;
import android.telephony.SubscriptionManager;
import java.lang.reflect.Method;

/**
 * Applies persistent CarrierConfig overrides for VoLTE/IMS on a given subscription ID.
 * Defaults to the active subscription on SIM slot 0 if no subId argument is provided.
 */
public class CarrierOverride {
    public static void main(String[] args) throws Exception {
        int subId = -1;
        if (args.length > 0) {
            subId = Integer.parseInt(args[0]);
        } else {
            try {
                Method getSubId = SubscriptionManager.class.getMethod("getSubId", int.class);
                int[] ids = (int[]) getSubId.invoke(null, 0);
                if (ids != null && ids.length > 0) {
                    subId = ids[0];
                }
            } catch (Throwable ignored) {
            }
            if (subId <= 0) {
                subId = SubscriptionManager.getDefaultSubscriptionId();
            }
        }
        System.out.println("Using subId = " + subId);

        Class<?> sm = Class.forName("android.os.ServiceManager");
        IBinder b = (IBinder) sm.getMethod("getService", String.class).invoke(null, "carrier_config");
        Class<?> stub = Class.forName("com.android.internal.telephony.ICarrierConfigLoader$Stub");
        Object loader = stub.getMethod("asInterface", IBinder.class).invoke(null, b);

        PersistableBundle pb = new PersistableBundle();
        pb.putBoolean("carrier_volte_available_bool", true);
        pb.putBoolean("carrier_volte_provisioned_bool", true);
        pb.putBoolean("carrier_wfc_ims_available_bool", true);
        pb.putBoolean("carrier_vt_available_bool", true);
        pb.putBoolean("carrier_supports_ss_over_ut_bool", true);
        pb.putBoolean("editable_enhanced_4g_lte_bool", true);
        pb.putBoolean("hide_enhanced_4g_lte_bool", false);

        Method overrideM = null;
        for (Method m : loader.getClass().getMethods()) {
            if ("overrideConfig".equals(m.getName())) {
                overrideM = m;
                break;
            }
        }
        System.out.println("Calling " + overrideM);
        overrideM.invoke(loader, subId, pb, true);
        System.out.println("overrideConfig done!");
    }
}
