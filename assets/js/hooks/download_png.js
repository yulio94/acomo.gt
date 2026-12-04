// Convierte la tarjeta semanal (SVG) a PNG de 1080×1350 y la descarga.
export const DownloadPng = {
  mounted() {
    this.el.addEventListener("click", () => {
      const svg = document.getElementById(this.el.dataset.target)
      if (!svg) return

      const clone = svg.cloneNode(true)
      clone.setAttribute("width", 1080)
      clone.setAttribute("height", 1350)
      const data = new XMLSerializer().serializeToString(clone)
      const url = URL.createObjectURL(new Blob([data], {type: "image/svg+xml;charset=utf-8"}))

      const img = new Image()
      img.onload = () => {
        const canvas = document.createElement("canvas")
        canvas.width = 1080
        canvas.height = 1350
        canvas.getContext("2d").drawImage(img, 0, 0, 1080, 1350)
        URL.revokeObjectURL(url)
        canvas.toBlob((blob) => {
          const a = document.createElement("a")
          a.href = URL.createObjectURL(blob)
          a.download = this.el.dataset.filename || "acomo.png"
          a.click()
          setTimeout(() => URL.revokeObjectURL(a.href), 1000)
        }, "image/png")
      }
      img.src = url
    })
  },
}
