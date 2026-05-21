package com.nesihkardas.sifre_yoneticisi

import android.app.assist.AssistStructure
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.os.CancellationSignal
import android.service.autofill.*
import android.view.autofill.AutofillId
import android.view.autofill.AutofillValue
import android.widget.RemoteViews
import androidx.annotation.RequiresApi

@RequiresApi(Build.VERSION_CODES.O)
class SifreAutofillService : AutofillService() {

    override fun onFillRequest(
        request: FillRequest,
        cancellationSignal: CancellationSignal,
        callback: FillCallback
    ) {
        val structure = request.fillContexts.lastOrNull()?.structure ?: run {
            callback.onSuccess(null)
            return
        }

        // Parse the structure to find autofill fields
        val fields = parseStructure(structure)
        
        if (fields.usernameId == null && fields.passwordId == null) {
            callback.onSuccess(null)
            return
        }

        // Get the web domain or app package
        val domain = fields.webDomain ?: fields.packageName ?: ""

        // Create an authentication intent to unlock the vault
        val authIntent = Intent(this, MainActivity::class.java).apply {
            putExtra("autofill_mode", true)
            putExtra("autofill_domain", domain)
        }

        val authPendingIntent = PendingIntent.getActivity(
            this,
            1001,
            authIntent,
            PendingIntent.FLAG_MUTABLE or PendingIntent.FLAG_CANCEL_CURRENT
        )

        // Create a presentation for the autofill popup
        val presentation = RemoteViews(packageName, android.R.layout.simple_list_item_1).apply {
            setTextViewText(android.R.id.text1, "Şifre Yöneticisi ile doldur")
        }

        val fillResponse = FillResponse.Builder()
            .setAuthentication(
                arrayOf(fields.usernameId, fields.passwordId).filterNotNull().toTypedArray(),
                authPendingIntent.intentSender,
                presentation
            )
            .build()

        callback.onSuccess(fillResponse)
    }

    override fun onSaveRequest(request: SaveRequest, callback: SaveCallback) {
        val structure = request.fillContexts.lastOrNull()?.structure ?: run {
            callback.onSuccess()
            return
        }

        val fields = parseStructure(structure)
        val username = fields.usernameValue ?: ""
        val password = fields.passwordValue ?: ""
        val domain = fields.webDomain ?: fields.packageName ?: ""

        if (username.isEmpty() && password.isEmpty()) {
            callback.onSuccess()
            return
        }

        // Launch the app to save the credentials
        val saveIntent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            putExtra("autofill_save", true)
            putExtra("autofill_username", username)
            putExtra("autofill_password", password)
            putExtra("autofill_domain", domain)
        }
        startActivity(saveIntent)

        callback.onSuccess()
    }

    private fun parseStructure(structure: AssistStructure): AutofillFields {
        val fields = AutofillFields()
        for (i in 0 until structure.windowNodeCount) {
            val windowNode = structure.getWindowNodeAt(i)
            parseNode(windowNode.rootViewNode, fields)
        }
        return fields
    }

    private fun parseNode(node: AssistStructure.ViewNode, fields: AutofillFields) {
        // Check web domain
        if (node.webDomain != null && fields.webDomain == null) {
            fields.webDomain = node.webDomain
        }
        if (node.idPackage != null && fields.packageName == null) {
            fields.packageName = node.idPackage
        }

        val hints = node.autofillHints
        val inputType = node.inputType
        val htmlInfo = node.htmlInfo

        if (hints != null && hints.isNotEmpty()) {
            for (hint in hints) {
                when {
                    hint.contains("username", ignoreCase = true) ||
                    hint.contains("email", ignoreCase = true) ||
                    hint == android.view.View.AUTOFILL_HINT_USERNAME ||
                    hint == android.view.View.AUTOFILL_HINT_EMAIL_ADDRESS -> {
                        fields.usernameId = node.autofillId
                        fields.usernameValue = node.autofillValue?.textValue?.toString()
                    }
                    hint.contains("password", ignoreCase = true) ||
                    hint == android.view.View.AUTOFILL_HINT_PASSWORD -> {
                        fields.passwordId = node.autofillId
                        fields.passwordValue = node.autofillValue?.textValue?.toString()
                    }
                }
            }
        } else {
            // Fallback: detect by input type
            val isPassword = (inputType and android.text.InputType.TYPE_TEXT_VARIATION_PASSWORD != 0) ||
                    (inputType and android.text.InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD != 0) ||
                    (inputType and android.text.InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD != 0)
            
            val isUsername = (inputType and android.text.InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS != 0) ||
                    (inputType and android.text.InputType.TYPE_TEXT_VARIATION_WEB_EMAIL_ADDRESS != 0)

            // Check HTML attributes for web forms
            val htmlType = htmlInfo?.attributes?.firstOrNull { it.first == "type" }?.second
            val htmlName = htmlInfo?.attributes?.firstOrNull { it.first == "name" }?.second ?: ""

            if (isPassword || htmlType == "password") {
                if (fields.passwordId == null) {
                    fields.passwordId = node.autofillId
                    fields.passwordValue = node.autofillValue?.textValue?.toString()
                }
            } else if (isUsername || htmlType == "email" || 
                       htmlName.contains("user", ignoreCase = true) ||
                       htmlName.contains("email", ignoreCase = true) ||
                       htmlName.contains("login", ignoreCase = true)) {
                if (fields.usernameId == null) {
                    fields.usernameId = node.autofillId
                    fields.usernameValue = node.autofillValue?.textValue?.toString()
                }
            }
        }

        // Recurse into children
        for (i in 0 until node.childCount) {
            parseNode(node.getChildAt(i), fields)
        }
    }

    data class AutofillFields(
        var usernameId: AutofillId? = null,
        var passwordId: AutofillId? = null,
        var usernameValue: String? = null,
        var passwordValue: String? = null,
        var webDomain: String? = null,
        var packageName: String? = null
    )
}
