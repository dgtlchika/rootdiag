package com.dgtlchika.rootdiag;

import android.app.Activity;
import android.content.Intent;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import java.io.File;
import java.io.FileOutputStream;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/**
 * rootdiag メイン画面。
 * 「診断を実行」ボタンで Diag を実行し、結果リストと切り分けサマリを表示する。
 * 結果テキストは共有（ACTION_SEND）と保存（アプリ専用フォルダ）ができる。
 */
public class MainActivity extends Activity {

    private TextView resultView;
    private Button shareButton;
    private Button saveButton;
    private String resultText = "";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        int pad = (int) (16 * getResources().getDisplayMetrics().density);
        root.setPadding(pad, pad, pad, pad);

        TextView title = new TextView(this);
        title.setText("rootdiag - root環境 診断");
        title.setTextSize(20);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        root.addView(title);

        TextView desc = new TextView(this);
        desc.setText("銀行アプリ等が止まる原因の切り分け用・読み取り専用ツールです。検知の回避・隠蔽は行いません。");
        desc.setTextSize(13);
        root.addView(desc);

        Button runButton = new Button(this);
        runButton.setText("診断を実行");
        root.addView(runButton);

        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        shareButton = new Button(this);
        shareButton.setText("結果を共有");
        shareButton.setEnabled(false);
        saveButton = new Button(this);
        saveButton.setText("結果を保存");
        saveButton.setEnabled(false);
        row.addView(shareButton, new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1));
        row.addView(saveButton, new LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1));
        root.addView(row);

        ScrollView scroll = new ScrollView(this);
        resultView = new TextView(this);
        resultView.setText("まだ診断を実行していません。");
        resultView.setTextSize(12);
        resultView.setTypeface(Typeface.MONOSPACE);
        resultView.setTextIsSelectable(true);
        scroll.addView(resultView);
        root.addView(scroll, new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, 0, 1));

        setContentView(root);

        runButton.setOnClickListener(v -> runDiag());
        shareButton.setOnClickListener(v -> shareResult());
        saveButton.setOnClickListener(v -> saveResult());
    }

    private void runDiag() {
        resultView.setText("診断を実行中…");
        shareButton.setEnabled(false);
        saveButton.setEnabled(false);
        new Thread(() -> {
            String text = Diag.run(this);
            runOnUiThread(() -> {
                resultText = text;
                resultView.setText(text);
                shareButton.setEnabled(true);
                saveButton.setEnabled(true);
            });
        }).start();
    }

    private void shareResult() {
        if (resultText.length() == 0) return;
        Intent intent = new Intent(Intent.ACTION_SEND);
        intent.setType("text/plain");
        intent.putExtra(Intent.EXTRA_SUBJECT, "rootdiag 診断結果");
        intent.putExtra(Intent.EXTRA_TEXT, resultText);
        startActivity(Intent.createChooser(intent, "診断結果を共有"));
    }

    private void saveResult() {
        if (resultText.length() == 0) return;
        String ts = new SimpleDateFormat("yyyyMMdd_HHmmss", Locale.JAPAN).format(new Date());
        File dir = getExternalFilesDir(null);
        if (dir == null) dir = getFilesDir();
        File file = new File(dir, "rootdiag_" + ts + ".txt");
        try (FileOutputStream fos = new FileOutputStream(file)) {
            fos.write(resultText.getBytes("UTF-8"));
            Toast.makeText(this, "保存しました: " + file.getAbsolutePath(), Toast.LENGTH_LONG).show();
        } catch (Exception e) {
            Toast.makeText(this, "保存に失敗しました: " + e.getMessage(), Toast.LENGTH_LONG).show();
        }
    }
}
