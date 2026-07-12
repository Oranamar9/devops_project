import jenkins.model.Jenkins
import org.csanchez.jenkins.plugins.kubernetes.KubernetesCloud
import com.cloudbees.plugins.credentials.SystemCredentialsProvider
import com.cloudbees.plugins.credentials.CredentialsScope
import com.cloudbees.plugins.credentials.domains.Domain
import org.jenkinsci.plugins.plaincredentials.impl.StringCredentialsImpl
import hudson.util.Secret

def j = Jenkins.get()
def epFile = new File('/var/jenkins_home/.eks-endpoint')
def tkFile = new File('/var/jenkins_home/.eks-token')
def self = new File('/var/jenkins_home/init.groovy.d/10-fix-eks-cloud.groovy')
try {
  if (!epFile.exists() || !tkFile.exists()) { println 'FIX-EKS: temp files missing; skipping'; return }
  def endpoint = epFile.text.trim()
  def token = tkFile.text.trim()

  def cloud = j.clouds.getByName('main')
  if (cloud instanceof KubernetesCloud) {
    cloud.setServerUrl(endpoint)
    println 'FIX-EKS: serverUrl -> ' + endpoint
  } else {
    println 'FIX-EKS: cloud main not found or wrong type'
  }

  def credId = '4522f2e3-0c75-41c2-856a-e3b4062b9838'
  def store = SystemCredentialsProvider.getInstance().getStore()
  def existing = store.getCredentials(Domain.global()).find { it.id == credId }
  def scope = existing != null ? existing.scope : CredentialsScope.GLOBAL
  def desc = 'EKS jenkins-admin bearer token'
  def newCred = new StringCredentialsImpl(scope, credId, desc, Secret.fromString(token))
  if (existing != null) {
    store.updateCredentials(Domain.global(), existing, newCred)
    println 'FIX-EKS: updated credential ' + credId
  } else {
    store.addCredentials(Domain.global(), newCred)
    println 'FIX-EKS: added credential ' + credId
  }

  j.save()
  println 'FIX-EKS: applied successfully.'
} finally {
  try { epFile.delete() } catch (e) {}
  try { tkFile.delete() } catch (e) {}
  try { self.delete() } catch (e) {}
}
