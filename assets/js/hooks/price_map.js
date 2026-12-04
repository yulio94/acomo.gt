// Mapa de precios con MapLibre + OpenStreetMap (OpenFreeMap).
// Recibe las gasolineras en data-points y luego por el evento "map:points".
import maplibregl from "maplibre-gl"

const escape = (s) =>
  String(s).replace(/[&<>"']/g, (c) => ({"&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;"}[c]))

export const PriceMap = {
  mounted() {
    this.markers = []
    this.fitted = false

    this.map = new maplibregl.Map({
      container: this.el,
      style: this.el.dataset.style,
      center: JSON.parse(this.el.dataset.center),
      zoom: 9,
      attributionControl: {compact: true},
      cooperativeGestures: window.matchMedia("(pointer: coarse)").matches,
    })
    this.map.addControl(new maplibregl.NavigationControl({showCompass: false}), "top-right")

    this.render(JSON.parse(this.el.dataset.points || "[]"))
    this.handleEvent("map:points", ({points}) => this.render(points))
  },

  render(points) {
    this.markers.forEach((m) => m.remove())
    this.markers = points.map((p) => {
      const el = document.createElement("button")
      el.type = "button"
      el.className = `price-pin price-pin--${p.kind}`
      el.textContent = p.label
      el.setAttribute("aria-label", `${p.name}: ${p.label}`)

      const popup = new maplibregl.Popup({offset: 18, closeButton: false}).setHTML(
        `<div style="display:flex;flex-direction:column;gap:4px;min-width:180px">
          <strong style="font-size:15px">${escape(p.name)}</strong>
          <span style="font-size:12px;color:#55636F">${escape(p.municipio)} · ${escape(p.detail)}</span>
          <a href="${escape(p.report_url)}" style="font-weight:600;font-size:14px;color:#0B5CAD;margin-top:4px">Reportar precio aquí</a>
        </div>`
      )

      return new maplibregl.Marker({element: el, anchor: "bottom"})
        .setLngLat([p.lng, p.lat])
        .setPopup(popup)
        .addTo(this.map)
    })

    if (!this.fitted && points.length > 0) {
      const bounds = new maplibregl.LngLatBounds()
      points.forEach((p) => bounds.extend([p.lng, p.lat]))
      this.map.fitBounds(bounds, {padding: 60, maxZoom: 13, duration: 0})
      this.fitted = true
    }
  },

  destroyed() {
    this.map && this.map.remove()
  },
}
