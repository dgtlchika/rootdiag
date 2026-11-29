package com.dgtlchika.rootdiag;

/**
 * Android Key Attestation 拡張（OID 1.3.6.1.4.1.11129.2.1.17）の最小 DER パーサ。
 *
 * 証明書チェーンの取得（Android Keystore 操作）は Diag 側の責務で、ここは
 * 拡張のバイト列を解釈する純粋なロジックだけを持つ（Android 非依存。
 * 開発環境の JVM 上で単体テストできるようにするため）。
 *
 * 対象スキーマ（AOSP の KeyDescription / AuthorizationList / RootOfTrust）:
 *   KeyDescription ::= SEQUENCE {
 *     attestationVersion        INTEGER,
 *     attestationSecurityLevel  ENUMERATED,
 *     keymasterVersion          INTEGER,
 *     keymasterSecurityLevel    ENUMERATED,
 *     attestationChallenge      OCTET STRING,
 *     uniqueId                  OCTET STRING,
 *     softwareEnforced          AuthorizationList,
 *     teeEnforced               AuthorizationList }
 *   RootOfTrust ::= SEQUENCE {   -- AuthorizationList 内の [704] EXPLICIT
 *     verifiedBootKey   OCTET STRING,
 *     deviceLocked      BOOLEAN,
 *     verifiedBootState ENUMERATED,
 *     verifiedBootHash  OCTET STRING }
 *
 * ここで読み取るのは「端末が提示した証明書の内容」だけであり、チェーンが
 * Google のルート証明書まで正しいか、失効していないかの検証は行わない
 * （オフラインでは実施できないため。呼び出し側の表示でもその旨を明記する）。
 */
public final class AttestParse {

    /** attestationSecurityLevel / keymasterSecurityLevel の値 */
    public static final int SEC_SOFTWARE = 0;
    public static final int SEC_TRUSTED_ENVIRONMENT = 1;
    public static final int SEC_STRONG_BOX = 2;

    /** verifiedBootState の値 */
    public static final int BOOT_VERIFIED = 0;
    public static final int BOOT_SELF_SIGNED = 1;
    public static final int BOOT_UNLOCKED = 2;
    public static final int BOOT_FAILED = 3;

    /** AuthorizationList 内の RootOfTrust のタグ番号（AOSP スキーマの [704]） */
    private static final int TAG_ROOT_OF_TRUST = 704;

    public static final class Result {
        public int attestationVersion = -1;
        public int attestationSecurityLevel = -1;
        public int keymasterVersion = -1;
        public int keymasterSecurityLevel = -1;
        public boolean hasRootOfTrust = false;
        public String verifiedBootKeyHex = "";
        public String verifiedBootHashHex = "";
        public boolean deviceLocked = false;
        public int verifiedBootState = -1;
    }

    private AttestParse() {
    }

    // ------------------------------------------------------------------
    // 最小 DER リーダ
    // ------------------------------------------------------------------

    private static final class Tlv {
        int tagClass;      // 0=universal, 2=context-specific
        boolean constructed;
        int tag;
        byte[] value;      // 値部分のみ
    }

    private static final class Reader {
        private final byte[] b;
        private int pos;

        Reader(byte[] b) {
            this.b = b;
        }

        boolean hasNext() {
            return pos < b.length;
        }

        Tlv next() throws IllegalArgumentException {
            if (pos >= b.length) throw new IllegalArgumentException("unexpected end");
            int first = b[pos++] & 0xFF;
            Tlv t = new Tlv();
            t.tagClass = (first >> 6) & 0x3;
            t.constructed = (first & 0x20) != 0;
            int tag = first & 0x1F;
            if (tag == 0x1F) {
                // 高タグ番号形式（基数128）
                tag = 0;
                int c;
                do {
                    if (pos >= b.length) throw new IllegalArgumentException("truncated tag");
                    c = b[pos++] & 0xFF;
                    tag = (tag << 7) | (c & 0x7F);
                } while ((c & 0x80) != 0);
            }
            t.tag = tag;
            if (pos >= b.length) throw new IllegalArgumentException("missing length");
            int lenByte = b[pos++] & 0xFF;
            int len;
            if ((lenByte & 0x80) == 0) {
                len = lenByte;
            } else {
                int n = lenByte & 0x7F;
                if (n == 0 || n > 4) throw new IllegalArgumentException("bad length form");
                len = 0;
                for (int i = 0; i < n; i++) {
                    if (pos >= b.length) throw new IllegalArgumentException("truncated length");
                    len = (len << 8) | (b[pos++] & 0xFF);
                }
            }
            if (len < 0 || pos + len > b.length) throw new IllegalArgumentException("length overrun");
            t.value = new byte[len];
            System.arraycopy(b, pos, t.value, 0, len);
            pos += len;
            return t;
        }
    }

    private static int parseInt(byte[] v) {
        if (v.length == 0 || v.length > 4) throw new IllegalArgumentException("bad integer");
        int r = 0;
        for (byte x : v) r = (r << 8) | (x & 0xFF);
        return r;
    }

    private static String hex(byte[] v) {
        StringBuilder sb = new StringBuilder(v.length * 2);
        for (byte x : v) {
            sb.append(Character.forDigit((x >> 4) & 0xF, 16));
            sb.append(Character.forDigit(x & 0xF, 16));
        }
        return sb.toString();
    }

    // ------------------------------------------------------------------
    // パース本体
    // ------------------------------------------------------------------

    /**
     * X509Certificate.getExtensionValue() が返す値（OCTET STRING で包まれた
     * KeyDescription）を解釈する。解釈できなければ例外を投げる。
     */
    public static Result parse(byte[] extensionValue) throws IllegalArgumentException {
        // 外側の OCTET STRING を剥がす
        Reader outer = new Reader(extensionValue);
        Tlv wrap = outer.next();
        if (wrap.tagClass != 0 || wrap.tag != 4) {
            throw new IllegalArgumentException("extension is not an octet string");
        }
        Reader top = new Reader(wrap.value);
        Tlv seq = top.next();
        if (seq.tagClass != 0 || seq.tag != 16 || !seq.constructed) {
            throw new IllegalArgumentException("KeyDescription is not a sequence");
        }
        Reader r = new Reader(seq.value);
        Result res = new Result();
        res.attestationVersion = parseInt(expect(r, 2).value);        // INTEGER
        res.attestationSecurityLevel = parseInt(expect(r, 10).value); // ENUMERATED
        res.keymasterVersion = parseInt(expect(r, 2).value);
        res.keymasterSecurityLevel = parseInt(expect(r, 10).value);
        expect(r, 4); // attestationChallenge（内容は使わない）
        expect(r, 4); // uniqueId（内容は使わない）
        parseAuthorizationList(expect(r, 16).value, res); // softwareEnforced
        if (r.hasNext()) {
            parseAuthorizationList(expect(r, 16).value, res); // teeEnforced
        }
        return res;
    }

    private static Tlv expect(Reader r, int universalTag) {
        Tlv t = r.next();
        if (t.tagClass != 0 || t.tag != universalTag) {
            throw new IllegalArgumentException("unexpected tag " + t.tag + ", want " + universalTag);
        }
        return t;
    }

    private static void parseAuthorizationList(byte[] seqValue, Result res) {
        Reader r = new Reader(seqValue);
        while (r.hasNext()) {
            Tlv t = r.next();
            if (t.tagClass == 2 && t.tag == TAG_ROOT_OF_TRUST) {
                parseRootOfTrust(t.value, res);
            }
            // それ以外の認可項目は読み飛ばす（TLV の長さで自動的にスキップされる）
        }
    }

    private static void parseRootOfTrust(byte[] wrapped, Result res) {
        Reader outer = new Reader(wrapped);
        Tlv seq = outer.next();
        if (seq.tagClass != 0 || seq.tag != 16) {
            throw new IllegalArgumentException("RootOfTrust is not a sequence");
        }
        Reader r = new Reader(seq.value);
        res.verifiedBootKeyHex = hex(expect(r, 4).value);
        Tlv locked = expect(r, 1); // BOOLEAN
        res.deviceLocked = locked.value.length > 0 && locked.value[0] != 0;
        res.verifiedBootState = parseInt(expect(r, 10).value);
        if (r.hasNext()) {
            res.verifiedBootHashHex = hex(expect(r, 4).value);
        }
        res.hasRootOfTrust = true;
    }
}
