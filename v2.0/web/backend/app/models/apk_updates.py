from sqlalchemy.types import String, TypeDecorator

from app.models.database import db, mysql_table_options, timestamp_type


class ApkRelease(db.Model):
    __tablename__ = 'apk_releases'
    __table_args__ = mysql_table_options.copy()

    id = db.Column(db.String(32), primary_key=True)
    version_code = db.Column(db.Integer, unique=True)
    version_name = db.Column(db.String(100))
    byte_size = db.Column(db.BigInteger, nullable=False)
    sha256 = db.Column(db.String(64))
    notes = db.Column(db.Text, nullable=False)
    status = db.Column(db.String(20), nullable=False)
    created_at = db.Column(timestamp_type, nullable=False)
    upload_expires_at = db.Column(timestamp_type, nullable=False)
    published_at = db.Column(timestamp_type)


class ApkChannel(db.Model):
    __tablename__ = 'apk_channels'
    __table_args__ = mysql_table_options.copy()

    name = db.Column(db.String(32), primary_key=True)
    version_code = db.Column(db.Integer, nullable=False)


class EstadoPublicacion(TypeDecorator):
    """Conserva los estados del contrato HTTP y los almacena en español."""

    impl = String(20)
    cache_ok = True
    hacia_bd = {'uploading': 'cargando', 'draft': 'borrador', 'published': 'publicada'}
    desde_bd = {valor: clave for clave, valor in hacia_bd.items()}

    def process_bind_param(self, value, dialect):
        return self.hacia_bd[value] if value is not None else None

    def process_result_value(self, value, dialect):
        return self.desde_bd[value] if value is not None else None


class PublicacionApk(db.Model):
    __tablename__ = 'publicaciones_apk'
    __table_args__ = mysql_table_options.copy()

    id = db.Column('id_publicacion', db.String(32), primary_key=True)
    version_code = db.Column('codigo_version', db.Integer, unique=True)
    version_name = db.Column('nombre_version', db.String(100))
    byte_size = db.Column('tamano_bytes', db.BigInteger, nullable=False)
    sha256 = db.Column(db.String(64).with_variant(db.CHAR(64), 'mysql'))
    notes = db.Column('notas', db.Text, nullable=False)
    status = db.Column('estado', EstadoPublicacion(), nullable=False)
    created_at = db.Column('creada_en', timestamp_type, nullable=False)
    upload_expires_at = db.Column('carga_vence_en', timestamp_type, nullable=False)
    published_at = db.Column('publicada_en', timestamp_type)


class CanalApk(db.Model):
    __tablename__ = 'canales_apk'
    __table_args__ = mysql_table_options.copy()

    name = db.Column('nombre', db.String(32), primary_key=True)
    version_code = db.Column('codigo_version', db.Integer,
                             db.ForeignKey('publicaciones_apk.codigo_version'), nullable=False)
