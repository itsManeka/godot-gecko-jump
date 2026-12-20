package com.chumgames.geckojump.google

import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import androidx.credentials.CredentialManager
import androidx.credentials.CredentialManagerCallback
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.GetCredentialResponse
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import androidx.credentials.exceptions.GetCredentialInterruptedException
import androidx.credentials.exceptions.GetCredentialProviderConfigurationException
import androidx.credentials.exceptions.GetCredentialUnsupportedException
import androidx.credentials.exceptions.NoCredentialException
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import com.google.android.libraries.identity.googleid.GoogleIdTokenParsingException
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import java.util.concurrent.Executor
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Login Google nativo (Credential Manager) para o Gecko Jump.
 *
 * API para o GDScript (singleton `GeckoGoogle`):
 * - `signIn(webClientId, nonce)`; o resultado chega por sinal, nunca por retorno.
 * - sinal `sign_in_success(id_token)`.
 * - sinal `sign_in_failed(code)`, com code em {cancelled, no_credential, unsupported, network, unknown}.
 *
 * Regra de seguranca: este arquivo nao escreve log nenhum. O ID token, o nonce e o e-mail nunca saem daqui
 * a nao ser pelo sinal de sucesso; a falha carrega so o codigo tipado, nunca a mensagem da excecao.
 */
class GeckoGoogle(godot: Godot) : GodotPlugin(godot) {

    private val emAndamento = AtomicBoolean(false)
    private val principal = Handler(Looper.getMainLooper())
    private val executor = Executor { tarefa -> principal.post(tarefa) }

    override fun getPluginName(): String = NOME

    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo(SINAL_SUCESSO, String::class.java),
        SignalInfo(SINAL_FALHA, String::class.java),
    )

    @UsedByGodot
    fun signIn(webClientId: String, nonce: String) {
        // Uma chamada com outra em andamento nao abre segunda folha: a nova falha como `unknown`.
        if (!emAndamento.compareAndSet(false, true)) {
            emitSignal(SINAL_FALHA, CODIGO_UNKNOWN)
            return
        }
        val atividade = activity
        if (atividade == null || webClientId.isEmpty()) {
            terminarComFalha(CODIGO_UNKNOWN)
            return
        }
        atividade.runOnUiThread {
            try {
                val opcao = GetSignInWithGoogleOption.Builder(webClientId).setNonce(nonce).build()
                val pedido = GetCredentialRequest.Builder().addCredentialOption(opcao).build()
                CredentialManager.create(atividade).getCredentialAsync(
                    atividade,
                    pedido,
                    CancellationSignal(),
                    executor,
                    object : CredentialManagerCallback<GetCredentialResponse, GetCredentialException> {
                        override fun onResult(result: GetCredentialResponse) {
                            tratarResposta(result)
                        }

                        override fun onError(e: GetCredentialException) {
                            terminarComFalha(codigoDe(e))
                        }
                    },
                )
            } catch (e: Exception) {
                terminarComFalha(CODIGO_UNKNOWN)
            }
        }
    }

    private fun tratarResposta(resposta: GetCredentialResponse) {
        val credencial = resposta.credential
        if (credencial is CustomCredential &&
            credencial.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL
        ) {
            try {
                val token = GoogleIdTokenCredential.createFrom(credencial.data).idToken
                emAndamento.set(false)
                emitSignal(SINAL_SUCESSO, token)
            } catch (e: GoogleIdTokenParsingException) {
                terminarComFalha(CODIGO_UNKNOWN)
            }
        } else {
            terminarComFalha(CODIGO_UNKNOWN)
        }
    }

    private fun terminarComFalha(codigo: String) {
        emAndamento.set(false)
        emitSignal(SINAL_FALHA, codigo)
    }

    private fun codigoDe(e: GetCredentialException): String = when (e) {
        is GetCredentialCancellationException -> CODIGO_CANCELLED
        is NoCredentialException -> CODIGO_NO_CREDENTIAL
        is GetCredentialUnsupportedException,
        is GetCredentialProviderConfigurationException -> CODIGO_UNSUPPORTED
        is GetCredentialInterruptedException -> CODIGO_NETWORK
        else -> CODIGO_UNKNOWN
    }

    private companion object {
        const val NOME = "GeckoGoogle"
        const val SINAL_SUCESSO = "sign_in_success"
        const val SINAL_FALHA = "sign_in_failed"
        const val CODIGO_CANCELLED = "cancelled"
        const val CODIGO_NO_CREDENTIAL = "no_credential"
        const val CODIGO_UNSUPPORTED = "unsupported"
        const val CODIGO_NETWORK = "network"
        const val CODIGO_UNKNOWN = "unknown"
    }
}
