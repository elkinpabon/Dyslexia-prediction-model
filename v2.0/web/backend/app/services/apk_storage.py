from datetime import datetime, timedelta, timezone

from azure.storage.blob import BlobSasPermissions, BlobServiceClient, ContentSettings, generate_blob_sas


class AzureApkStorage:
    """El navegador escribe solo en staging; el archivo publicado es inmutable."""

    def __init__(self, connection_string, container):
        self._service = BlobServiceClient.from_connection_string(
            connection_string, connection_timeout=10, read_timeout=30,
        )
        self._container = container

    @staticmethod
    def staging(release_id):
        return f'staging/{release_id}.apk'

    @staticmethod
    def verified(release_id):
        return f'verified/{release_id}.apk'

    def upload_url(self, release_id, expires):
        return self._signed_url(self.staging(release_id), BlobSasPermissions(create=True, write=True), expires)

    def download_url(self, release_id):
        expires = datetime.now(timezone.utc) + timedelta(hours=1)
        return self._signed_url(self.verified(release_id), BlobSasPermissions(read=True), expires)

    def _signed_url(self, name, permissions, expires):
        blob = self._service.get_blob_client(self._container, name)
        token = generate_blob_sas(
            account_name=blob.account_name, container_name=self._container, blob_name=name,
            account_key=self._service.credential.account_key, permission=permissions,
            expiry=expires, protocol='https',
        )
        return f'{blob.url}?{token}'

    def staging_chunks(self, release_id, expected_size):
        blob = self._service.get_blob_client(self._container, self.staging(release_id))
        # Leer como máximo un byte adicional para detectar cargas de otro tamaño.
        return blob.download_blob(offset=0, length=expected_size + 1).chunks()

    def promote(self, release_id, path, verified_hash):
        from azure.core.exceptions import ResourceExistsError

        blob = self._service.get_blob_client(self._container, self.verified(release_id))
        try:
            with path.open('rb') as content:
                blob.upload_blob(
                    content, overwrite=False, metadata={'sha256': verified_hash},
                    content_settings=ContentSettings(
                        content_type='application/vnd.android.package-archive',
                        content_disposition='attachment; filename="DyslexiaApp.apk"',
                    ),
                )
        except ResourceExistsError:
            if blob.get_blob_properties().metadata.get('sha256') != verified_hash:
                raise

    def verify_available(self, release_id, byte_size, verified_hash):
        blob = self._service.get_blob_client(self._container, self.verified(release_id))
        props = blob.get_blob_properties()
        return props.size == byte_size and props.metadata.get('sha256') == verified_hash
