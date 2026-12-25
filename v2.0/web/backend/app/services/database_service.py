"""
Servicio de base de datos para operaciones CRUD
"""
import logging
from datetime import datetime
from uuid import uuid4
from app.models.database import db, User, Child, TestResult, ActivityRound, SesionActividad, VersionModelo
from sqlalchemy.exc import IntegrityError, SQLAlchemyError

logger = logging.getLogger(__name__)


class DatabaseService:
    """Servicio para operaciones de base de datos"""
    
    # ============ USERS ============
    
    @staticmethod
    def create_user(user_data):
        """Crear un nuevo usuario"""
        try:
            user = User(
                id=user_data['id'],
                name=user_data['name'],
                age=user_data['age'],
                gender=user_data['gender'],
                native_lang=user_data.get('native_lang', True),
                other_lang=user_data.get('other_lang', False)
            )
            db.session.add(user)
            db.session.commit()
            return user
        except SQLAlchemyError as e:
            db.session.rollback()
            raise e
    
    @staticmethod
    def get_user(user_id):
        """Obtener usuario por ID"""
        return User.query.get(user_id)
    
    @staticmethod
    def get_all_users(limit=None, offset=0):
        """Obtener usuarios (paginado si se indica limit)"""
        query = User.query.order_by(User.created_at.desc())
        if limit is not None:
            query = query.offset(offset).limit(limit)
        return query.all()
    
    @staticmethod
    def update_user(user_id, user_data):
        """Actualizar usuario"""
        try:
            user = User.query.get(user_id)
            if not user:
                return None
            
            for key in ('name', 'age', 'gender', 'native_lang', 'other_lang'):
                if key in user_data:
                    setattr(user, key, user_data[key])
            
            user.updated_at = datetime.utcnow()
            db.session.commit()
            return user
        except SQLAlchemyError as e:
            db.session.rollback()
            raise e
    
    @staticmethod
    def delete_user(user_id):
        """Eliminar usuario"""
        try:
            user = User.query.get(user_id)
            if not user:
                return False
            
            db.session.delete(user)
            db.session.commit()
            return True
        except SQLAlchemyError as e:
            db.session.rollback()
            raise e
    
    # ============ CHILDREN ============
    
    @staticmethod
    def create_child(child_data):
        """Crear un nuevo niño"""
        try:
            user_id = child_data.get('user_id')
            
            # Asegurar que el usuario (tutor) existe
            user = User.query.get(user_id)
            if not user:
                logger.warning(
                    "Usuario %s no existe, creando automáticamente", user_id
                )
                user = User(
                    id=user_id,
                    name=child_data.get('tutor_name', f'Tutor {user_id}'),
                    age=0,
                    gender='M',
                    native_lang=True,
                    other_lang=False
                )
                db.session.add(user)
                db.session.flush()
            
            # Preparar datos del niño con valores por defecto
            from app.services.learning_service import personal_child

            child = personal_child(
                user_id,
                id=child_data.get('id'),
                name=child_data.get('name', 'Sin nombre'),
                age=child_data.get('age', 0),
                gender=child_data.get('gender', 'M'),  # Por defecto 'M'
                birth_date=child_data.get('birth_date')
            )
            
            logger.info(
                "Creando Child id=%s age=%s user_id=%s",
                child.id, child.age, child.user_id,
            )

            db.session.add(child)
            db.session.commit()

            # Obtener los datos ANTES de desatachar
            child_id = child.id

            # Desatachar el objeto para evitar problemas con transacciones
            db.session.expunge(child)

            logger.info("Niño guardado en BD (ID: %s)", child_id)
            return child

        except SQLAlchemyError:
            db.session.rollback()
            logger.exception("Error SQLAlchemy creando niño")
            raise
        except Exception:
            db.session.rollback()
            logger.exception("Error general creando niño")
            raise
    
    @staticmethod
    def get_child(child_id):
        """Obtener niño por ID"""
        return Child.query.get(child_id)
    
    @staticmethod
    def get_all_children(limit=None, offset=0):
        """Obtener niños (paginado si se indica limit)"""
        query = Child.query.order_by(Child.created_at.desc())
        if limit is not None:
            query = query.offset(offset).limit(limit)
        return query.all()
    
    @staticmethod
    def get_children_by_user(user_id):
        """Obtener todos los niños de un usuario"""
        return Child.query.filter_by(user_id=user_id).order_by(Child.created_at.desc()).all()
    
    @staticmethod
    def update_child(child_id, child_data):
        """Actualizar niño"""
        try:
            child = Child.query.get(child_id)
            if not child:
                return None
            
            for key in ('name', 'age', 'gender', 'birth_date'):
                if key in child_data:
                    setattr(child, key, child_data[key])
            
            child.updated_at = datetime.utcnow()
            db.session.commit()
            return child
        except SQLAlchemyError as e:
            db.session.rollback()
            raise e
    
    @staticmethod
    def delete_child(child_id):
        """Eliminar niño"""
        try:
            child = Child.query.get(child_id)
            if not child:
                return False
            
            db.session.delete(child)
            db.session.commit()
            return True
        except SQLAlchemyError as e:
            db.session.rollback()
            raise e
    
    # ============ GET OR CREATE HELPERS ============
    
    @staticmethod
    def get_or_create_user(user_id, user_data=None):
        """Obtener o crear usuario si no existe"""
        user = User.query.get(user_id)
        if not user and user_data:
            user = User(
                id=user_id,
                name=user_data.get('name', f'Usuario {user_id}'),
                age=user_data.get('age', 0),
                gender=user_data.get('gender', 'Unknown'),
                native_lang=user_data.get('native_lang', True),
                other_lang=user_data.get('other_lang', False)
            )
            db.session.add(user)
            db.session.flush()
            logger.info("Usuario creado automáticamente: %s", user_id)
        return user
    
    @staticmethod
    def get_or_create_child(child_id, child_data=None):
        """Obtener o crear niño si no existe"""
        child = Child.query.get(child_id)
        if not child and child_data:
            from app.services.learning_service import personal_child

            child = personal_child(
                child_data['user_id'],
                id=child_id,
                name=child_data.get('name', f'Niño {child_id}'),
                age=child_data.get('age', 0),
                gender=child_data.get('gender', 'Unknown'),
                birth_date=child_data.get('birth_date')
            )
            db.session.add(child)
            db.session.flush()
            logger.info("Niño creado automáticamente: %s", child_id)
        return child
    
    # ============ TEST RESULTS ============
    
    @staticmethod
    def create_test_result(result_data, *, sesion=None, commit=True):
        """Crear un nuevo resultado de prueba"""
        try:
            # Asegurar que el usuario existe
            user_id = result_data['user_id']
            user_info = result_data.get('user_info', {})
            account = DatabaseService.get_or_create_user(user_id, user_info)
            
            # Asegurar que el niño existe (si se proporciona)
            child_id = result_data.get('child_id')
            if child_id:
                child_info = result_data.get('child_info', {})
                child_info['user_id'] = user_id  # Vincular al padre
                DatabaseService.get_or_create_child(child_id, child_info)

            from app.models.learning import MembresiaEspacio
            from app.services.learning_service import set_adult_role

            if not db.session.get(MembresiaEspacio, (user_id, user_id)):
                set_adult_role(account)
                db.session.flush()
            detalles = result_data.get('details') or {}
            version = detalles.get('model_version') or 'no-registrada'
            modelo_id = 'cribado-' + version
            if db.session.get(VersionModelo, modelo_id) is None:
                try:
                    with db.session.begin_nested():
                        db.session.add(VersionModelo(
                            id=modelo_id, codigo_modelo='cribado', version=version,
                            referencia_artefacto='bundle de cribado',
                        ))
                except IntegrityError:
                    if db.session.get(VersionModelo, modelo_id) is None:
                        raise
            nueva_sesion = sesion is None
            if nueva_sesion:
                duracion = result_data.get('duration_seconds')
                sesion_id = uuid4().hex
                sesion = SesionActividad(
                    id=sesion_id, space_id=user_id, owner_id=user_id, child_id=child_id,
                    version_id='screening_test', client_id=result_data.get('client_id') or sesion_id,
                    origen='movil' if child_id else 'administrativo',
                    edad_durante_actividad=user_info.get('age'),
                    genero_durante_actividad=user_info.get('gender'),
                    espanol_materno_durante_actividad=user_info.get('native_lang'),
                    otro_idioma_durante_actividad=user_info.get('other_lang'),
                    duracion_ms=duracion * 1000 if duracion is not None else None,
                )

            test_result = TestResult(
                sesion=sesion,
                model_id=modelo_id,
                activity_id=result_data['activity_id'],
                activity_name=result_data['activity_name'],
                result=result_data['result'],
                probability=result_data['probability'],
                confidence=result_data['confidence'],
                risk_level=result_data['risk_level'],
                duration_seconds=result_data.get('duration_seconds'),
                total_clicks=result_data.get('total_clicks'),
                total_hits=result_data.get('total_hits'),
                total_misses=result_data.get('total_misses'),
                details=result_data.get('details')
            )
            db.session.add(test_result)
            db.session.flush()  # Para obtener el ID
            
            # Crear rondas si existen
            if nueva_sesion and result_data.get('rounds'):
                for round_data in result_data['rounds']:
                    activity_round = ActivityRound(
                        space_id=sesion.space_id, session_id=sesion.id, version_id=sesion.version_id,
                        round_number=round_data['round_number'],
                        clicks=round_data.get('clicks', 0),
                        hits=round_data.get('hits', 0),
                        misses=round_data.get('misses', 0),
                        score=round_data.get('score', 0.0),
                        attempts=round_data.get('attempts', 0),
                        time_seconds=round_data.get('time_seconds', 0.0)
                    )
                    db.session.add(activity_round)
            
            if commit:
                db.session.commit()
            return test_result
        except SQLAlchemyError as e:
            db.session.rollback()
            raise e
    
    @staticmethod
    def get_test_result(result_id):
        """Obtener resultado por ID"""
        return TestResult.query.get(result_id)
    
    @staticmethod
    def get_all_test_results(limit=None, offset=0):
        """Obtener resultados (paginado si se indica limit)"""
        query = TestResult.query.order_by(TestResult.timestamp.desc())
        if limit is not None:
            query = query.offset(offset).limit(limit)
        return query.all()
    
    @staticmethod
    def get_test_results_by_user(user_id):
        """Obtener resultados de un usuario"""
        return TestResult.query.filter_by(user_id=user_id).order_by(TestResult.timestamp.desc()).all()
    
    @staticmethod
    def get_test_results_by_child(child_id):
        """Obtener resultados de un niño"""
        return TestResult.query.filter_by(child_id=child_id).order_by(TestResult.timestamp.desc()).all()
    
    @staticmethod
    def get_recent_test_results(limit=10):
        """Obtener resultados recientes"""
        return TestResult.query.order_by(TestResult.timestamp.desc()).limit(limit).all()
    
    # ============ STATISTICS ============
    
    @staticmethod
    def get_statistics():
        """Obtener estadísticas generales"""
        try:
            total_users = User.query.count()
            total_children = Child.query.count()
            total_tests = TestResult.query.count()
            positive_tests = TestResult.query.filter_by(result='SÍ').count()
            negative_tests = TestResult.query.filter_by(result='NO').count()
            
            # Calcular riesgo promedio
            avg_risk = db.session.query(db.func.avg(TestResult.probability)).scalar()
            if avg_risk is not None:
                avg_risk = float(avg_risk) * 100
            
            return {
                'total_users': total_users,
                'total_children': total_children,
                'total_tests': total_tests,
                'positive_tests': positive_tests,
                'negative_tests': negative_tests,
                'average_risk': float(avg_risk) if avg_risk else 0.0
            }
        except SQLAlchemyError as e:
            raise e
    
    # ============ ACTIVITY ROUNDS ============
    
    @staticmethod
    def get_rounds_by_test(test_result_id):
        """Obtener rondas de un resultado de prueba"""
        result = db.session.get(TestResult, test_result_id)
        return result.rounds if result else []
