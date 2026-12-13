"""HU-04B / RNF-01: sincronización FIFO, conflictos con alternativas e idempotencia."""

from datetime import timedelta

from conftest import auth, cupo_en_horas

from app.models import HoraMedica, SolicitudDiferida


def test_sync_fifo_conflicto_alternativas_e_idempotencia(
    cliente, crear_cupo, token_paciente, db_session
):
    momento = cupo_en_horas(28)
    cupo_a = crear_cupo(momento)
    cupo_b = crear_cupo(momento + timedelta(minutes=30))

    lote = {
        "solicitudes": [
            {
                "client_request_id": "sync-0001",
                "operacion": "reservar_hora",
                "payload": {"motivo": "Control general", "cupo_id": cupo_a.id},
            },
            {
                "client_request_id": "sync-0002",
                "operacion": "reservar_hora",
                "payload": {"motivo": "Control general", "cupo_id": cupo_a.id},
            },
            {
                "client_request_id": "sync-0003",
                "operacion": "reservar_hora",
                "payload": {"motivo": "Control anual", "cupo_id": cupo_b.id},
            },
        ]
    }

    respuesta = cliente.post("/sync/solicitudes", json=lote, headers=auth(token_paciente))
    assert respuesta.status_code == 200, respuesta.text
    resultados = respuesta.json()
    assert [r["client_request_id"] for r in resultados] == [
        "sync-0001", "sync-0002", "sync-0003"
    ]
    assert resultados[0]["estado"] == "PROCESADA"
    assert resultados[1]["estado"] == "CONFLICTO"
    assert resultados[1]["alternativas"], "El conflicto debe proponer cupos alternativos"
    assert resultados[2]["estado"] == "PROCESADA"
    assert db_session.query(HoraMedica).count() == 2
    assert db_session.query(SolicitudDiferida).count() == 3

    reintento = cliente.post("/sync/solicitudes", json=lote, headers=auth(token_paciente))
    assert reintento.status_code == 200
    assert all(r["idempotente"] for r in reintento.json())
    assert db_session.query(HoraMedica).count() == 2, "El reintento no debe duplicar citas"
