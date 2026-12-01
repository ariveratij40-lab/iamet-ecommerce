'use client';

import Link from 'next/link';
import { useEffect, useState } from 'react';
import { CART_KEY, parseCart } from '../lib/cart';

export function CartLink() {
  const [units, setUnits] = useState(0);

  useEffect(() => {
    const update = () => {
      const items = parseCart(window.localStorage.getItem(CART_KEY));
      setUnits(items.reduce((sum, line) => sum + line.quantity, 0));
    };
    update();
    window.addEventListener('ecom-cart-updated', update);
    window.addEventListener('storage', update);
    return () => {
      window.removeEventListener('ecom-cart-updated', update);
      window.removeEventListener('storage', update);
    };
  }, []);

  return (
    <Link className="nav-link" href="/carrito">
      Carrito{units > 0 ? ` · ${units}` : ''}
    </Link>
  );
}
