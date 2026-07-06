from flask import jsonify

class Response:
    """Utilidad para respuestas estandarizadas"""
    
    @staticmethod
    def success(data=None, message="Éxito", status_code=200):
        """Respuesta exitosa"""
        return jsonify({
            "success": True,
            "message": message,
            "data": data
        }), status_code
    
    @staticmethod
    def error(message, status_code=400, error_code=None):
        """Respuesta de error"""
        return jsonify({
            "success": False,
            "message": message,
            "error_code": error_code
        }), status_code
    
    @staticmethod
    def validation_error(errors):
        """Error de validación"""
        return jsonify({
            "success": False,
            "message": "Errores de validación",
            "errors": errors
        }), 422
