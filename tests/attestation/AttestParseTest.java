import java.nio.file.Files;
import java.nio.file.Paths;

import com.dgtlchika.rootdiag.AttestParse;

/**
 * AttestParse の JVM 単体テスト。
 * 入力は gen_test_vectors.py が生成した合成 DER（実在の証明書ではない）。
 *
 * 使い方:
 *   python3 gen_test_vectors.py case1.der case2.der
 *   javac -d out ../../app/src/com/dgtlchika/rootdiag/AttestParse.java AttestParseTest.java
 *   java -cp out AttestParseTest case1.der case2.der
 */
public class AttestParseTest {

    private static int pass = 0;
    private static int fail = 0;

    private static void eq(String name, Object got, Object want) {
        if (String.valueOf(got).equals(String.valueOf(want))) {
            pass++;
            System.out.println("PASS: " + name);
        } else {
            fail++;
            System.out.println("FAIL: " + name + " got=" + got + " want=" + want);
        }
    }

    public static void main(String[] args) throws Exception {
        AttestParse.Result r1 = AttestParse.parse(Files.readAllBytes(Paths.get(args[0])));
        eq("case1 attestationVersion", r1.attestationVersion, 100);
        eq("case1 attestationSecurityLevel", r1.attestationSecurityLevel, AttestParse.SEC_TRUSTED_ENVIRONMENT);
        eq("case1 keymasterVersion", r1.keymasterVersion, 100);
        eq("case1 keymasterSecurityLevel", r1.keymasterSecurityLevel, AttestParse.SEC_TRUSTED_ENVIRONMENT);
        eq("case1 hasRootOfTrust", r1.hasRootOfTrust, true);
        eq("case1 deviceLocked", r1.deviceLocked, true);
        eq("case1 verifiedBootState", r1.verifiedBootState, AttestParse.BOOT_VERIFIED);
        eq("case1 verifiedBootKeyHex", r1.verifiedBootKeyHex, "11".repeat(32));
        eq("case1 verifiedBootHashHex", r1.verifiedBootHashHex, "22".repeat(32));

        AttestParse.Result r2 = AttestParse.parse(Files.readAllBytes(Paths.get(args[1])));
        eq("case2 attestationVersion", r2.attestationVersion, 4);
        eq("case2 attestationSecurityLevel", r2.attestationSecurityLevel, AttestParse.SEC_SOFTWARE);
        eq("case2 hasRootOfTrust", r2.hasRootOfTrust, true);
        eq("case2 deviceLocked", r2.deviceLocked, false);
        eq("case2 verifiedBootState", r2.verifiedBootState, AttestParse.BOOT_UNLOCKED);
        eq("case2 verifiedBootKeyHex", r2.verifiedBootKeyHex, "00".repeat(32));
        eq("case2 verifiedBootHashHex empty", r2.verifiedBootHashHex, "");

        boolean threw = false;
        try {
            AttestParse.parse(new byte[]{0x04, 0x03, 0x01, 0x02, 0x03});
        } catch (IllegalArgumentException e) {
            threw = true;
        }
        eq("garbage input throws", threw, true);

        System.out.println("結果: PASS " + pass + " / FAIL " + fail);
        if (fail > 0) System.exit(1);
    }
}
