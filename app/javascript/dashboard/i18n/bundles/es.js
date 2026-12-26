const files = import.meta.glob('../locale/es/*.json', {
  eager: true,
  import: 'default',
});

export default Object.assign({}, ...Object.values(files));
