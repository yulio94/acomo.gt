// "Usar mi ubicación": manda lat/lng al formulario para ordenar las
// gasolineras por distancia. La ubicación no se guarda.
// Con data-auto="true" la pide sola, pero solo si ya hay permiso.
export const Geo = {
  mounted() {
    this.el.addEventListener("click", () => this.locate())

    if (this.el.dataset.auto === "true" && navigator.permissions) {
      navigator.permissions
        .query({name: "geolocation"})
        .then((status) => status.state === "granted" && this.locate())
        .catch(() => {})
    }
  },

  locate() {
    if (!navigator.geolocation) return
    navigator.geolocation.getCurrentPosition(
      ({coords}) => this.pushEventTo(this.el, "ubicacion", {lat: coords.latitude, lng: coords.longitude}),
      () => {},
      {enableHighAccuracy: true, timeout: 10000, maximumAge: 60000}
    )
  },
}
